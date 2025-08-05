local M = {}

-- Plugin configuration
local config = {
  icon = '👥',
  show_icon = true,
  max_owners = 3,
  separator = ',',
}

-- Cache for parsed CODEOWNERS data
local codeowners_cache = {}
local cache_timestamp = 0

-- Find CODEOWNERS file in project
local function find_codeowners_file()
  local current_dir = vim.fn.expand('%:p:h')
  
  -- Check if we're in a git repository
  local ok, git_root = pcall(function()
    return vim.fn.systemlist('git -C ' .. vim.fn.shellescape(current_dir) .. ' rev-parse --show-toplevel')[1]
  end)
  
  if not ok or vim.v.shell_error ~= 0 or not git_root or git_root == '' then
    return nil
  end
  
  local possible_paths = {
    git_root .. '/CODEOWNERS',
    git_root .. '/.github/CODEOWNERS',
    git_root .. '/docs/CODEOWNERS'
  }
  
  for _, path in ipairs(possible_paths) do
    if vim.fn.filereadable(path) == 1 then
      return path
    end
  end
  
  return nil
end

-- Parse CODEOWNERS file
local function parse_codeowners(filepath)
  local file = io.open(filepath, 'r')
  if not file then
    return {}
  end
  
  local rules = {}
  for line in file:lines() do
    line = line:match('^%s*(.-)%s*$') -- trim whitespace
    
    -- Skip empty lines and comments
    if line ~= '' and not line:match('^#') then
      local parts = vim.split(line, '%s+')
      if #parts >= 2 then
        local pattern = parts[1]
        local owners = {}
        for i = 2, #parts do
          table.insert(owners, parts[i])
        end
        table.insert(rules, {pattern = pattern, owners = owners})
      end
    end
  end
  
  file:close()
  return rules
end

-- Convert glob pattern to Lua pattern
local function glob_to_pattern(glob)
  local pattern = glob
  pattern = pattern:gsub('%.', '%%.')
  pattern = pattern:gsub('%*%*/', '.-/')
  pattern = pattern:gsub('%*', '[^/]*')
  pattern = pattern:gsub('%?', '[^/]')
  return pattern
end

-- Check if file matches glob pattern
local function matches_pattern(filepath, glob_pattern)
  if glob_pattern:sub(1, 1) == '/' then
    -- Absolute path from repo root
    glob_pattern = glob_pattern:sub(2)
  end
  
  local lua_pattern = glob_to_pattern(glob_pattern)
  
  -- Handle directory patterns
  if glob_pattern:sub(-1) == '/' then
    return filepath:match('^' .. lua_pattern) ~= nil
  end
  
  -- Exact match or suffix match
  return filepath:match('^' .. lua_pattern .. '$') ~= nil or 
         filepath:match('/' .. lua_pattern .. '$') ~= nil
end

-- Get owners for current file
local function get_file_owners()
  local current_file = vim.fn.expand('%:p')
  local codeowners_file = find_codeowners_file()
  
  if not codeowners_file then
    return {}
  end
  
  local file_stat = vim.loop.fs_stat(codeowners_file)
  if not file_stat then
    return {}
  end
  
  -- Check cache validity
  if codeowners_cache.filepath ~= codeowners_file or 
     cache_timestamp < file_stat.mtime.sec then
    codeowners_cache = {
      filepath = codeowners_file,
      rules = parse_codeowners(codeowners_file)
    }
    cache_timestamp = file_stat.mtime.sec
  end
  
  local git_root = vim.fn.systemlist('git -C ' .. vim.fn.expand('%:p:h') .. ' rev-parse --show-toplevel')[1]
  if vim.v.shell_error ~= 0 then
    return {}
  end
  
  local relative_path = current_file:sub(#git_root + 2) -- +2 to remove leading slash
  
  -- Find matching owners (last match wins)
  local owners = {}
  for _, rule in ipairs(codeowners_cache.rules) do
    if matches_pattern(relative_path, rule.pattern) then
      owners = rule.owners
    end
  end
  
  return owners
end

-- Format owners for display
local function format_owners(owners)
  if #owners == 0 then
    return ''
  end
  
  -- Remove @ prefix for cleaner display
  local clean_owners = {}
  for _, owner in ipairs(owners) do
    if type(owner) == 'string' then
      clean_owners[#clean_owners + 1] = owner:gsub('^@', '')
    end
  end
  
  local formatted = ''
  if #clean_owners == 1 then
    formatted = clean_owners[1]
  elseif #clean_owners <= config.max_owners then
    formatted = table.concat(clean_owners, config.separator)
  else
    formatted = clean_owners[1] .. ' +' .. (#clean_owners - 1)
  end
  
  if config.show_icon then
    return config.icon .. ' ' .. formatted
  end
  
  return formatted
end

-- Main function for lualine
function M.codeowners()
  local ok, result = pcall(function()
    local owners = get_file_owners()
    return format_owners(owners)
  end)
  
  if not ok then
    return ''
  end
  
  return result
end

-- Setup function
function M.setup(opts)
  opts = opts or {}
  
  -- Merge user config with defaults
  config = vim.tbl_deep_extend('force', config, opts)
end

-- Get current configuration
function M.get_config()
  return vim.deepcopy(config)
end

return M