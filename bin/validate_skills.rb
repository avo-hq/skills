#!/usr/bin/env ruby
# Every skills/*/SKILL.md must have YAML frontmatter that a spec-compliant
# parser accepts, with `name` matching its directory. The skills CLI silently
# drops skills whose frontmatter doesn't parse — an unquoted ": " in a plain
# scalar description is the usual culprit; use a `>-` block scalar instead.
require "yaml"
require "json"

root = File.expand_path("..", __dir__)
errors = []

# Same silent-failure shape as the frontmatter: a malformed manifest just means
# the plugin never installs.
%w[plugin.json marketplace.json].each do |name|
  JSON.parse(File.read("#{root}/.claude-plugin/#{name}"))
rescue JSON::ParserError, Errno::ENOENT => e
  errors << ".claude-plugin/#{name}: #{e.message}"
end

Dir.glob("#{root}/skills/*/SKILL.md").sort.each do |path|
  rel = path.delete_prefix("#{root}/")
  frontmatter = File.read(path).split(/^---$/, 3)[1]

  if frontmatter.nil?
    errors << "#{rel}: missing --- frontmatter"
    next
  end

  begin
    data = YAML.safe_load(frontmatter)
  rescue Psych::SyntaxError => e
    errors << "#{rel}: invalid YAML — #{e.message}"
    next
  end

  expected = File.basename(File.dirname(path))
  errors << "#{rel}: name is #{data["name"].inspect}, expected #{expected.inspect}" unless data["name"] == expected
  errors << "#{rel}: missing description" if data["description"].to_s.strip.empty?
  errors << "#{rel}: missing metadata.requires-gem (\"none — Community\" or the gem name)" if data.dig("metadata", "requires-gem").to_s.strip.empty?
end

if errors.empty?
  puts "OK — #{Dir.glob("#{root}/skills/*/SKILL.md").size} skills valid"
else
  warn errors.join("\n")
  exit 1
end
