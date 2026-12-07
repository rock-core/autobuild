# frozen_string_literal: true

require 'autobuild/test'

module Autobuild
    describe Python do
        attr_reader :root_dir, :package, :prefix

        before do
            @root_dir = make_tmpdir
            @package = Autobuild.python :package
            @prefix = File.join(root_dir, "python-prefix")

            package.prefix = @prefix
            Python.instance_variable_set(:@user_site, nil)
        end

        after do
            Python.instance_variable_set(:@user_site, nil)
        end

        it "stores user site for later use" do
            output = flexmock
            status = flexmock
            output.should_receive(:read).and_return("/lib/python3/site-packages")
            status.should_receive("value.success?").and_return(true)
            flexmock(Open3).should_receive(:popen3)
                           .and_return([nil, output, nil, status])
                           .once

            Python.user_site(prefix)
            other = File.join(root_dir, "other-prefix")
            assert_equal File.join(other, "lib", "python3", "site-packages"),
                         Python.user_site(other)
        end

        it "uses the user site as python path" do
            flexmock(Autobuild).should_receive(:windows?).and_return(false)
            flexmock(Python).should_receive(:user_site).with(prefix)
                            .and_return("site")
            assert_equal "site", package.python_path
        end

        it "uses the nt scheme site-packages as python path on Windows" do
            flexmock(Autobuild).should_receive(:windows?).and_return(true)
            assert_equal File.join(prefix, "Lib", "site-packages"),
                         package.python_path
        end
    end
end
