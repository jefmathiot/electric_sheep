lib = File.expand_path('lib', __dir__)
$LOAD_PATH.unshift(lib) unless $LOAD_PATH.include?(lib)
require 'electric_sheep/version'

Gem::Specification.new do |spec|
  spec.name          = "electric_sheep"
  spec.version       = ElectricSheep::VERSION
  spec.authors       = [
                        "Benoit Anselme",
                        "Sylvain Didier",
                        "Patrice Izzo",
                        "Jef Mathiot",
                        "Fabrice Nourisson",
                        "Eric Hartmann",
                        "Benjamin Severac",
                        "Christophe Vilayphiou"
                       ]
  spec.email         = ["humans@electricsheep.io"]
  spec.description   = %q{A backup system for Application Developers.}
  spec.summary       = %q{A backup system for Application Developers and DevOps.}
  spec.homepage      = "https://github.com/servebox/electric_sheep"
  spec.license       = "MIT"

  spec.files         = if File.directory?(File.join(__dir__, '.git'))
                         `git -C #{__dir__} ls-files -z`.split("\x0")
                       else
                         Dir.glob('{bin,lib,templates}/**/*', base: __dir__) +
                           %w(electric_sheep.gemspec LICENSE.txt README.md)
                       end
  spec.files.reject! { |fn| fn =~ %r{^(acceptance|build|docs|features|spec|packaging)/} }
  spec.executables   = spec.files.grep(%r{^bin/}) { |f| File.basename(f) }
  spec.require_paths = ["lib"]

  spec.required_ruby_version = '>= 4.0'
  spec.metadata['rubygems_mfa_required'] = 'true'

  spec.add_dependency 'activesupport', '>= 7.1', '< 9'
  spec.add_dependency 'bcrypt_pbkdf', '~> 1.1'
  spec.add_dependency 'colorize', '~> 1.1'
  spec.add_dependency 'ed25519', '~> 1.3'
  spec.add_dependency 'fog-aws', '~> 3.20'
  spec.add_dependency 'fugit', '~> 1.11'
  spec.add_dependency 'lumberjack', '~> 1.2'
  spec.add_dependency 'mail', '~> 2.8'
  spec.add_dependency 'net-scp', '~> 4.0'
  spec.add_dependency 'net-sftp', '~> 4.0'
  spec.add_dependency 'net-ssh', '~> 8.0'
  spec.add_dependency 'premailer', '~> 1.21'
  spec.add_dependency 'table_print', '~> 1.5'
  spec.add_dependency 'thor', '~> 1.3'
end
