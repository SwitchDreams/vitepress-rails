# frozen_string_literal: true

require "rake"
require "shellwords"
require "thor"
require "tmpdir"

RSpec.describe Vitepress::Rails::Tasks do
  let(:tasks) { File.expand_path("../../lib/vitepress/tasks/vitepress", __dir__) }

  around do |example|
    original = ENV.delete("VITEPRESS_DOCS_DIR")
    Dir.mktmpdir do |dir|
      Dir.chdir(dir) { Rake.with_application { example.run } }
    end
  ensure
    ENV["VITEPRESS_DOCS_DIR"] = original
  end

  before do
    allow(Rails).to receive(:root).and_return(Pathname.pwd)
    FileUtils.touch([".gitignore", "yarn.lock"])
    FileUtils.mkdir_p("public")
  end

  def install
    generator = Class.new(Thor) { include Thor::Actions }
    generator.source_root(tasks)
    template = generator.new
    commands = []
    allow(template).to receive(:say)
    allow(template).to receive(:run) { |command| commands << Shellwords.split(command) }
    path = File.join(tasks, "init/install.rb")
    template.instance_eval(File.read(path), path)
    commands
  end

  def build
    Rake::Task.define_task(:environment)
    runner = Object.new.extend(Rake::DSL)
    expect(runner).to receive(:system).with("yarn docs:build").and_return(true)
    path = File.join(tasks, "build.rake")
    runner.instance_eval(File.read(path), path)
    Rake::Task["vitepress:build"].invoke
  end

  it "keeps docs as the default source directory" do
    expect(install).to include(["yarn", "set-script", "docs:build", "vitepress build docs"])
    expect(File).to exist("docs/index.md")
  end

  it "installs the configuration, ignores and scripts for a nested directory" do
    ENV["VITEPRESS_DOCS_DIR"] = "manual/user guide"
    commands = install
    expect(File).to exist("manual/user guide/index.md")
    expect(File).to exist("manual/user guide/.vitepress/config.js")
    expect(File.read(".gitignore")).to include("manual/user guide/.vitepress/dist", "manual/user guide/.vitepress/cache")
    %w[build dev].each do |action|
      command = commands.find { |args| args[2] == "docs:#{action}" }
      expect(Shellwords.split(command.last)).to eq(["vitepress", action, "manual/user guide"])
    end
  end

  it "copies nested build output to Rails without changing the public mount" do
    ENV["VITEPRESS_DOCS_DIR"] = "guides/project"
    dist = "guides/project/.vitepress/dist"
    FileUtils.mkdir_p(["#{dist}/api", "#{dist}/assets", "guides/project/public"])
    File.write("#{dist}/api/index.html", "page")
    File.write("#{dist}/assets/site.css", "styles")
    File.write("guides/project/public/logo.svg", "logo")

    build
    expect(File.read("app/views/pages/api/index.html")).to eq("page")
    expect(File.read("public/docs/assets/site.css")).to eq("styles")
    expect(File.read("public/docs/logo.svg")).to eq("logo")
  end

  it "rejects the root and paths outside the application before changing files" do
    ["", ".", "../outside", "docs/../../escape", "/tmp/outside"].each do |path|
      ENV["VITEPRESS_DOCS_DIR"] = path
      expect { install }.to raise_error(ArgumentError, /VITEPRESS_DOCS_DIR/)
    end
    expect(File.read(".gitignore")).to be_empty
  end
end
