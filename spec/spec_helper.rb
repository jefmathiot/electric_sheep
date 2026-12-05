require 'simplecov'

SimpleCov.start do
  add_filter '/spec/'
end

ENV['ELECTRIC_SHEEP_ENV'] = 'test'

require 'electric_sheep'
require 'minitest'
require 'minitest/spec'
require 'minitest/autorun'
require 'minitest/pride'
require 'minitest-implicit-subject'
require 'mocha/minitest'

require 'support/hosts'
require 'support/hosted'
require 'support/shell_metadata'
require 'support/options'
require 'support/command'
require 'support/queue'
require 'support/transport'
require 'support/files'
require 'support/tools'

ENV['ELECTRIC_SHEEP_HOME'] = Dir.mktmpdir
