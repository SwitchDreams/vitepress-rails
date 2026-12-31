# frozen_string_literal: true

require "vitepress/rails/tasks"

namespace :vitepress do
  desc "Build your docs"
  task build: :environment do
    Dir.chdir(Rails.root) do
      source = Vitepress::Rails::Tasks.docs_dir
      raise "vitepress-rails: Missing documentation directory: #{source}" unless Dir.exist?(source)

      command = Vitepress::Rails::Tasks.build_command
      unless system command
        raise "vitepress-rails: Command build failed, ensure `#{command}` runs without errors"
      end

      dist = File.join(source, ".vitepress", "dist")
      Dir.glob("**/*.html", base: dist).each do |file|
        dest = File.join("app/views/pages", file)
        FileUtils.mkdir_p(File.dirname(dest))
        FileUtils.copy_file(File.join(dist, file), dest)
      end

      # The public mount is independent of the source directory.
      FileUtils.mkdir_p("public/docs")
      assets = File.join(dist, "assets")
      FileUtils.copy_entry(assets, "public/docs/assets") if Dir.exist?(assets)
      public_files = File.join(source, "public")
      FileUtils.copy_entry(public_files, "public/docs") if Dir.exist?(public_files)
    end
  end
end

if Rake::Task.task_defined?("assets:precompile")
  Rake::Task["assets:precompile"].enhance(["vitepress:build"])
end
