# frozen_string_literal: true

require "json"
require "shellwords"
require "vitepress/rails/tasks"

docs_dir = Vitepress::Rails::Tasks.docs_dir

if Rails.root.join(".gitignore").exist?
  # High voltage generated files
  append_to_file(".gitignore", %(\n/app/views/pages/*\n!app/views/pages/.keep\n))
  # Vitepress generated files
  append_to_file(".gitignore", %(\n#{docs_dir}/.vitepress/dist\n#{docs_dir}/.vitepress/cache\n))
  # Public assets for rails
  append_to_file(".gitignore", %(\npublic/assets\n))
end

unless Rails.root.join("package.json").exist?
  say "Add default package.json"
  copy_file "#{__dir__}/package.json", "package.json"
end

tool = Vitepress::Rails::Tasks.tool
say "Detected package manager: #{tool}"

say "Install vitepress"
run Vitepress::Rails::Tasks.add_package_command("vitepress")

say "Add build scripts"
scripts = {
  "docs:dev" => Shellwords.join(["vitepress", "dev", docs_dir]),
  "docs:build" => Shellwords.join(["vitepress", "build", docs_dir])
}

if tool == :npm && %x(npx -v).to_f < 8.0
  say %(Add "scripts": #{JSON.generate(scripts)} to your package.json), :green
else
  scripts.each do |name, command|
    if [:bun, :yarn].include?(tool)
      run Shellwords.join([tool.to_s, "set-script", name, command])
    else
      run Shellwords.join(["npm", "pkg", "set", "scripts.#{name}=#{command}"])
    end
  end
end

say "Default vitepress config"
copy_file "#{__dir__}/config.js", "#{docs_dir}/.vitepress/config.js"
copy_file "#{__dir__}/index.md", "#{docs_dir}/index.md"

say "Vitepress installed successfully!", :green
say "Run '#{Vitepress::Rails::Tasks.dev_command}' to start the dev server"
