require "bundler/gem_tasks"
require "rake/testtask"

task 'default'
task 'gem' => 'build'

Rake::TestTask.new(:test) do |t|
    t.libs << "lib" << Dir.pwd

    test_files = Rake::FileList['test/**/test_*.rb']
    test_files.exclude('test/import/test_cvs.rb') unless File.executable?('/usr/bin/cvs')
    svn_available =
        system("svn", "--version", "--quiet", out: File::NULL, err: File::NULL)
    test_files.exclude('test/import/test_svn.rb') unless svn_available
    t.test_files = test_files
end
