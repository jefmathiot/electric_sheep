require 'bundler/gem_tasks'

require 'rake/testtask'
require 'rubocop/rake_task'

Rake::TestTask.new do |t|
  t.libs << 'spec'
  t.pattern = 'spec/**/*_spec.rb'
  t.warning = false
end

RuboCop::RakeTask.new

task default: %i[test rubocop]
