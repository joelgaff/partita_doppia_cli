require "yaml"
require "fileutils"

module PartitaDoppiaCli
  # Where the books are and the token to read them with. Kept in
  # ~/.config/partita_doppia/config.yml, readable by its owner only;
  # PD_URL and PD_TOKEN in the environment win over the file.
  class Config
    def initialize(env: ENV)
      @env = env
    end

    def url   = clean_url(@env["PD_URL"] || file["url"])
    def token = (@env["PD_TOKEN"] || file["token"]).to_s.strip.then { |t| t.empty? ? nil : t }
    def complete? = !url.nil? && !token.nil?

    def save(url:, token:)
      FileUtils.mkdir_p(File.dirname(path), mode: 0o700)
      File.open(path, File::WRONLY | File::CREAT | File::TRUNC, 0o600) { |f| f.write(YAML.dump("url" => clean_url(url), "token" => token.to_s.strip)) }
      File.chmod(0o600, path)
      @file = nil
    end

    def forget
      FileUtils.rm_f(path)
      @file = nil
    end

    def path
      home = @env["XDG_CONFIG_HOME"].to_s.empty? ? File.join(@env["HOME"] || Dir.home, ".config") : @env["XDG_CONFIG_HOME"]
      File.join(home, "partita_doppia", "config.yml")
    end

    private

    def file
      @file ||= File.exist?(path) ? (YAML.safe_load(File.read(path)) || {}) : {}
    end

    def clean_url(value)
      value = value.to_s.strip.sub(%r{/+\z}, "")
      value.empty? ? nil : value
    end
  end
end
