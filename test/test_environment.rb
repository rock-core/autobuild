require 'autobuild/test'

module Autobuild
    describe Environment do
        before do
            @env = Environment.new
        end

        def path(*entries)
            entries.join(File::PATH_SEPARATOR)
        end

        # Executables are recognized by their extension on Windows
        def executable_name(name)
            Autobuild.windows? ? "#{name}.exe" : name
        end

        describe "an inherited environment variable" do
            before do
                Autobuild::ORIGINAL_ENV['AUTOBUILD_TEST'] = path('val1', 'val0')
                @env = Environment.new
                @env.inherit 'AUTOBUILD_TEST'
            end

            it "is available right after the inherit call" do
                assert_equal path('val1', 'val0'), @env["AUTOBUILD_TEST"]
            end

            describe "push_path" do
                it "does not re-read the inherited environment" do
                end
                it "adds the new path at the beginning of the variable, before the inherited environment" do
                    @env.push 'AUTOBUILD_TEST', 'newval1'
                    @env.push 'AUTOBUILD_TEST', 'newval0'
                    assert_equal path('newval1', 'newval0', 'val1', 'val0'),
                                 @env.resolved_env['AUTOBUILD_TEST']
                end
            end
            describe "#env_add_path" do
                it "does not re-read the inherited environment" do
                    Autobuild::ORIGINAL_ENV['AUTOBUILD_TEST'] = path('val2', 'val3')
                    @env.add 'AUTOBUILD_TEST', 'newval'
                    assert_equal path('newval', 'val1', 'val0'),
                                 @env.resolved_env['AUTOBUILD_TEST']
                end
                it "adds the new path at the end of the variable, before the inherited environment" do
                    @env.add 'AUTOBUILD_TEST', 'newval0'
                    @env.add 'AUTOBUILD_TEST', 'newval1'
                    assert_equal path('newval1', 'newval0', 'val1', 'val0'),
                                 @env.resolved_env['AUTOBUILD_TEST']
                end
            end
            describe "#env_set" do
                it "does not reinitialize the inherited environment" do
                    Autobuild::ORIGINAL_ENV['AUTOBUILD_TEST'] = path('val2', 'val3')
                    @env.set 'AUTOBUILD_TEST', 'newval'
                    assert_equal path('newval', 'val1', 'val0'), @env.resolved_env['AUTOBUILD_TEST']
                end
                it "resets the current value to the expected one" do
                    @env.set 'AUTOBUILD_TEST', 'newval0', 'newval1'
                    assert_equal path('newval0', 'newval1', 'val1', 'val0'), @env.resolved_env['AUTOBUILD_TEST']
                    @env.set 'AUTOBUILD_TEST', 'newval2', 'newval3'
                    assert_equal path('newval2', 'newval3', 'val1', 'val0'), @env.resolved_env['AUTOBUILD_TEST']
                end
            end
            describe "#env_clear" do
                it "completely unsets the variable" do
                    @env.clear 'AUTOBUILD_TEST'
                    assert_nil @env.resolved_env['AUTOBUILD_TEST']
                end
            end
        end
        describe "cmake paths" do
            before do
                @prefix_base = File.join(__dir__, "prefix")
                flexmock(@env).should_receive(:arch_names).and_return(["i386-linux-gnu"])
                flexmock(@env).should_receive(:arch_size).and_return(32)
            end
            it "sets cmake environment if prefix has cmake files" do
                @env.add_prefix(File.join(@prefix_base, "one"))
                refute @env["CMAKE_MODULE_PATH"]
                assert_equal File.join(@prefix_base, "one"),
                             @env.resolved_env["CMAKE_PREFIX_PATH"]
                @env.reset

                @env.add_prefix(File.join(@prefix_base, "two"))
                refute @env["CMAKE_MODULE_PATH"]
                assert_equal File.join(@prefix_base, "two"),
                             @env.resolved_env["CMAKE_PREFIX_PATH"]
                @env.reset

                @env.add_prefix(File.join(@prefix_base, "three"))
                refute @env["CMAKE_PREFIX_PATH"]
                assert_equal File.join(@prefix_base, "three"),
                             @env.resolved_env["CMAKE_MODULE_PATH"]
                @env.reset

                @env.add_prefix(File.join(@prefix_base, "four"))
                assert_equal File.join(@prefix_base, "four"),
                             @env.resolved_env["CMAKE_PREFIX_PATH"]
                assert_equal File.join(@prefix_base, "four"),
                             @env.resolved_env["CMAKE_MODULE_PATH"]
                @env.reset

                @env.add_prefix(File.join(@prefix_base, "five"))
                refute @env["CMAKE_PREFIX_PATH"]
                refute @env["CMAKE_MODULE_PATH"]
            end
        end
        describe "PATH from prefixes" do
            before do
                @prefix = make_tmpdir
                FileUtils.mkdir_p File.join(@prefix, "bin")
                FileUtils.mkdir_p File.join(@prefix, "Scripts")
            end
            it "adds bin" do
                flexmock(Autobuild).should_receive(:windows?).and_return(false)
                @env.add_prefix(@prefix, ["PATH"])
                assert_equal [File.join(@prefix, "bin")], @env.value("PATH", inheritance_mode: :ignore)
            end
            it "also adds python's Scripts on Windows" do
                flexmock(Autobuild).should_receive(:windows?).and_return(true)
                @env.add_prefix(@prefix, ["PATH"])
                assert_equal [File.join(@prefix, "bin"), File.join(@prefix, "Scripts")].sort,
                             @env.value("PATH", inheritance_mode: :ignore).sort
            end
        end
        describe "a not-inherited environment variable" do
            before do
                Autobuild::ORIGINAL_ENV['AUTOBUILD_TEST'] = path('val1', 'val0')
                @env.reset 'AUTOBUILD_TEST'
            end

            describe "#env_push_path" do
                it "adds the new path at the beginning of the variable" do
                    @env.push 'AUTOBUILD_TEST', 'newval1'
                    @env.push 'AUTOBUILD_TEST', 'newval0'
                    assert_equal path('newval1', 'newval0'),
                                 @env.resolved_env['AUTOBUILD_TEST']
                end
            end
            describe "#env_add_path" do
                it "adds the new path at the end of the variable" do
                    @env.add 'AUTOBUILD_TEST', 'newval0'
                    @env.add 'AUTOBUILD_TEST', 'newval1'
                    assert_equal path('newval1', 'newval0'),
                                 @env.resolved_env['AUTOBUILD_TEST']
                end
            end
            describe "#env_clear" do
                it "completely unsets the variable" do
                    @env.clear 'AUTOBUILD_TEST'
                    assert_nil @env.resolved_env['AUTOBUILD_TEST']
                end
            end
        end

        describe "find_in_path" do
            before do
                @env = Environment.new
            end

            it "returns the first file matching the name in PATH by default" do
                @env.set 'PATH', @tempdir
                path = File.join(@tempdir, 'test')
                FileUtils.touch path
                assert_equal path, @env.find_in_path('test')
            end

            it "returns nil if the name cannot be found" do
                assert_nil @env.find_in_path('test')
            end

            it "ignores non-files" do
                other_dir = make_tmpdir
                @env.set 'PATH', @tempdir, other_dir
                FileUtils.mkdir File.join(@tempdir, 'test')
                path = File.join(other_dir, 'test')
                FileUtils.touch path
                assert_equal path, @env.find_in_path('test')
            end
        end

        describe "find_executable_in_path" do
            before do
                @env = Environment.new
            end

            it "returns the first executable file matching the name in PATH by default" do
                @env.set 'PATH', @tempdir
                path = File.join(@tempdir, executable_name('test'))
                FileUtils.touch path
                File.chmod 0o755, path
                assert_equal path, @env.find_executable_in_path('test')
            end

            it "returns nil if the name cannot be found" do
                assert_nil @env.find_executable_in_path('test')
            end

            it "ignores non-executable files" do
                other_dir = make_tmpdir
                @env.set 'PATH', @tempdir, other_dir
                FileUtils.touch File.join(@tempdir, 'test')
                path = File.join(other_dir, executable_name('test'))
                FileUtils.touch path
                File.chmod 0o755, path
                assert_equal path, @env.find_executable_in_path('test')
            end

            it "ignores non-files" do
                other_dir = make_tmpdir
                @env.set 'PATH', @tempdir, other_dir
                FileUtils.mkdir File.join(@tempdir, executable_name('test'))
                path = File.join(other_dir, executable_name('test'))
                FileUtils.touch path
                File.chmod 0o755, path
                assert_equal path, @env.find_executable_in_path('test')
            end

            it "resolves a command name with the PATHEXT extensions on Windows" do
                flexmock(Autobuild).should_receive(:windows?).and_return(true)
                pathext = ENV['PATHEXT']
                ENV['PATHEXT'] = '.COM;.EXE'
                @env.set 'PATH', @tempdir
                path = File.join(@tempdir, 'test.exe')
                FileUtils.touch path
                File.chmod 0o755, path
                assert_equal path, @env.find_executable_in_path('test')
            ensure
                ENV['PATHEXT'] = pathext
            end

            it "appends PATHEXT to names that contain a dot on Windows" do
                flexmock(Autobuild).should_receive(:windows?).and_return(true)
                pathext = ENV['PATHEXT']
                ENV['PATHEXT'] = '.EXE'
                assert_equal %w[python3.11 python3.11.exe],
                             Environment.executable_candidates('python3.11')
                assert_equal %w[python.EXE],
                             Environment.executable_candidates('python.EXE')
            ensure
                ENV['PATHEXT'] = pathext
            end
        end

        describe "#export_env_ps1" do
            before do
                @export = Environment::ExportedEnvironment.new(Hash.new, [], Hash.new)
                flexmock(@env).should_receive(:exported_environment).and_return(@export)
                @sep = "'#{File::PATH_SEPARATOR}'"
            end

            def export_ps1
                io = StringIO.new
                @env.export_env_ps1(io)
                io.string
            end

            it "quotes values as PowerShell literals" do
                @export.set['A'] = ["C:\\it's $(evil)", "b\u2019c"]
                @export.set['B'] = [false]
                assert_equal "${env:A} = @('C:\\it''s $(evil)', 'b\u2019\u2019c') "\
                             "-join #{@sep}\n${env:B} = 'false'\n", export_ps1
            end

            it "removes unset variables" do
                @export.unset << 'A'
                assert_equal "Remove-Item -LiteralPath 'Env:A' "\
                             "-ErrorAction SilentlyContinue\n", export_ps1
            end

            it "inserts the inherited value in place of the placeholder" do
                @export.update['A'] = [%w[a $A $B], %w[c]]
                assert_equal <<~PS1, export_ps1
                    if (${env:A}) {
                        ${env:A} = @('a', ${env:A}, '$B') -join #{@sep}
                    } else {
                        ${env:A} = 'c'
                    }
                PS1
            end
        end

        describe "inheritance on Windows" do
            before do
                @original_env = Autobuild::ORIGINAL_ENV.dup
                Autobuild::ORIGINAL_ENV.delete('PATH')
                Autobuild::ORIGINAL_ENV['Path'] = "/inherited/bin"
                flexmock(Autobuild).should_receive(:windows?).and_return(true)
                @env = Environment.new
            end

            after do
                Autobuild::ORIGINAL_ENV.replace(@original_env)
            end

            it "matches variable names case-insensitively" do
                @env.inherit 'PATH'
                assert_equal ["/inherited/bin"], @env.value('PATH')
            end
        end

        describe "#isolate" do
            before do
                @original_env = Autobuild::ORIGINAL_ENV.dup
                Autobuild::ORIGINAL_ENV['AUTOBUILD_TEST'] = "val"
                Autobuild::ORIGINAL_ENV['PATH'] = "/inherited/bin"
                @env = Environment.new
                @env.inherit 'AUTOBUILD_TEST', 'PATH'
            end

            after do
                Autobuild::ORIGINAL_ENV.replace(@original_env)
            end

            it "stops inheriting variables" do
                @env.isolate
                assert_equal "", @env.resolved_env['AUTOBUILD_TEST']
                assert_equal %w[AUTOBUILD_TEST],
                             @env.exported_environment.set.keys & %w[AUTOBUILD_TEST]
            end

            it "stops inheriting PATH on non-Windows platforms" do
                flexmock(Autobuild).should_receive(:windows?).and_return(false)
                @env.isolate
                refute_includes @env.value('PATH'), "/inherited/bin"
                assert_includes @env.exported_environment.set.keys, 'PATH'
            end

            it "keeps inheriting PATH on Windows" do
                flexmock(Autobuild).should_receive(:windows?).and_return(true)
                @env.isolate
                refute @env.inherit?
                refute @env.inherit?('AUTOBUILD_TEST')
                assert_equal ["/inherited/bin"], @env.value('PATH')
                assert_equal [["$PATH"], []], @env.exported_environment.update['PATH']
            end

            it "keeps inheriting PATH on Windows even if it was not marked as inherited" do
                flexmock(Autobuild).should_receive(:windows?).and_return(true)
                env = Environment.new
                env.isolate
                env.add_path 'PATH', '/prefix/bin'
                assert_equal ["/prefix/bin", "/inherited/bin"], env.value('PATH')
            end
        end

        describe "environment_from_export" do
            before do
                @export = Environment::ExportedEnvironment.new(
                    Hash.new, [], Hash.new)
            end

            it "imports unset values from the base environment" do
                assert_equal Hash['BLA' => '1'], Environment.
                    environment_from_export(@export, 'BLA' => '1')
            end

            it "gets overriden by 'set' values" do
                @export.set['BLA'] = ['2']
                assert_equal Hash['BLA' => '2'], Environment.
                    environment_from_export(@export, 'BLA' => '1')
            end

            it "gets deleted by 'unset' values" do
                @export.unset << 'BLA'
                assert_equal Hash.new, Environment.
                    environment_from_export(@export, 'BLA' => '1')
            end

            it "injects the current value in the placeholder for 'update' values" do
                @export.update['BLA'] = [%w[a b $BLA c], []]
                assert_equal Hash['BLA' => path('a', 'b', '1', 'c')], Environment.
                    environment_from_export(@export, 'BLA' => '1')
            end

            it "returns the without-inheritance value if the current env entry is unset" do
                @export.update['BLA'] = [%w[a b $BLA c], %w[d e f]]
                assert_equal Hash['BLA' => path('d', 'e', 'f')], Environment.
                    environment_from_export(@export, Hash.new)
            end
        end
    end
end
