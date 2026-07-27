#!/usr/bin/env ruby
# Every skills/*/SKILL.md must have YAML frontmatter that a spec-compliant
# parser accepts, with `name` matching its directory. The skills CLI silently
# drops skills whose frontmatter doesn't parse — an unquoted ": " in a plain
# scalar description is the usual culprit; use a `>-` block scalar instead.
require "yaml"

root = File.expand_path("..", __dir__)
errors = []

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
end

if errors.empty?
  puts "OK — #{Dir.glob("#{root}/skills/*/SKILL.md").size} skills valid"
else
  warn errors.join("\n")
  exit 1
end
