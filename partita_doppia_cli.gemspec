require_relative "lib/partita_doppia_cli/version"

Gem::Specification.new do |spec|
  spec.name        = "partita_doppia_cli"
  spec.version     = PartitaDoppiaCli::VERSION
  spec.authors     = [ "Joel Gaff Jr" ]
  spec.summary     = "pd: the command line for Partita Doppia's books"
  spec.description = "Reads a Partita Doppia installation through its JSON API. Made for people at a terminal and for agents."
  spec.homepage    = "https://github.com/joelgaff/partita_doppia_cli"
  spec.license     = "MIT"
  spec.required_ruby_version = ">= 3.2"

  spec.files         = Dir["lib/**/*.rb", "exe/*", "README.md", "SKILL.md", "LICENSE*"]
  spec.bindir        = "exe"
  spec.executables   = [ "pd" ]
  spec.require_paths = [ "lib" ]

  spec.add_dependency "thor", "~> 1.3"
end
