local codeowners = require('codeowners')

describe('codeowners', function()
  before_each(function()
    -- Reset configuration before each test
    codeowners.setup()
  end)

  describe('setup', function()
    it('should accept empty configuration', function()
      assert.has_no.errors(function()
        codeowners.setup()
      end)
    end)

    it('should accept custom configuration', function()
      codeowners.setup({
        icon = '🔒',
        max_owners = 5,
        separator = ' | '
      })
      
      local config = codeowners.get_config()
      assert.equals('🔒', config.icon)
      assert.equals(5, config.max_owners)
      assert.equals(' | ', config.separator)
    end)
  end)

  describe('codeowners', function()
    it('should return a string', function()
      local result = codeowners.codeowners()
      assert.is_string(result)
    end)

    it('should not error when called multiple times', function()
      assert.has_no.errors(function()
        codeowners.codeowners()
        codeowners.codeowners()
        codeowners.codeowners()
      end)
    end)

    it('should handle missing git repository gracefully', function()
      -- This test would need to be run outside a git repository
      local result = codeowners.codeowners()
      assert.equals('', result)
    end)
  end)

  describe('configuration', function()
    it('should use default icon when show_icon is true', function()
      codeowners.setup({ show_icon = true })
      local config = codeowners.get_config()
      assert.is_true(config.show_icon)
      assert.equals('👥', config.icon)
    end)

    it('should disable icon when show_icon is false', function()
      codeowners.setup({ show_icon = false })
      local config = codeowners.get_config()
      assert.is_false(config.show_icon)
    end)
  end)
end)