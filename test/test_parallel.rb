require 'autobuild/test'

module Autobuild
    describe RakeTaskParallelism do
        describe RakeTaskParallelism::JobServer do
            before do
                @job_server = RakeTaskParallelism::JobServer.new(3)
            end

            after do
                @job_server.close
            end

            it "gives back the tokens it got" do
                @job_server.put("x")
                assert_equal "+++x", @job_server.get(4)
                @job_server.put("+x+")
                assert_equal "+x+", @job_server.get(3)
            end

            it "accepts a count of generic tokens" do
                @job_server.put(2)
                assert_equal "+++++", @job_server.get(5)
            end

            it "returns the tokens available without waiting" do
                assert_equal "++", @job_server.get_up_to(2)
                assert_equal "+", @job_server.get_up_to(5)
                assert_equal "", @job_server.get_up_to(5)
                assert_equal "", @job_server.get_up_to(0)
            end

            it "makes the token pool available as a FIFO" do
                skip "no FIFO support on this platform" if Autobuild.windows?

                assert File.pipe?(@job_server.fifo_path)
                assert_equal "fifo:#{@job_server.fifo_path}",
                             @job_server.jobserver_auth
                File.open(@job_server.fifo_path, File::RDWR) do |io|
                    assert_equal "++", io.read(2)
                    io.write("x")
                end
                assert_equal "+x", @job_server.get(2)
            end

            it "falls back to an anonymous pipe without FIFO support" do
                @job_server.close
                flexmock(File).should_receive(:mkfifo).and_raise(NotImplementedError)
                @job_server = RakeTaskParallelism::JobServer.new(1)
                assert_nil @job_server.jobserver_auth
                assert_equal "+", @job_server.get
            end

            it "removes the FIFO when closed" do
                skip "no FIFO support on this platform" if Autobuild.windows?

                path = @job_server.fifo_path
                @job_server.close
                refute File.exist?(path)
            end
        end

        describe '#invoke_parallel' do
            before do
                @tasks = (0...10).map { |i| Rake::Task.define_task(i.to_s) }

                @runner = RakeTaskParallelism.new

                @tasks[0].enhance([@tasks[1], @tasks[2]])
                @tasks[1].enhance([@tasks[3]])
                @tasks[2].enhance([@tasks[3]])

                @recorder = flexmock
            end

            after do
                @runner.close
            end

            it 'yields completed tasks in the main thread' do
                main_thread = Thread.current
                order = []
                callback = proc do |task|
                    assert_equal main_thread, Thread.current
                    order << task
                end

                @runner.invoke_parallel(@tasks[0, 4].shuffle,
                                        completion_callback: callback)

                assert_equal @tasks[3], order[0]
                assert_equal @tasks[1, 2].to_set, order[1, 2].to_set
                assert_equal @tasks[0], order[3]
            end

            it 'considers a task only once' do
                @recorder.should_receive(:called).with(0).once
                @recorder.should_receive(:called).with(3).once
                @tasks[0].enhance { @recorder.called(0) }
                @tasks[3].enhance { @recorder.called(3) }

                @runner.invoke_parallel(@tasks.shuffle)
            end

            it 'processes tasks in dependency order' do
                mutex = Mutex.new
                order = []
                4.times do |i|
                    @tasks[i].enhance { mutex.synchronize { order << i } }
                end

                @runner.invoke_parallel(@tasks.shuffle)

                assert_equal [1, 2].to_set, order[1, 2].to_set
                assert_equal 3, order.first
                assert_equal 0, order.last
            end

            describe 'disabled packages' do
                it 'does not invoke a disabled task' do
                    2.times do |i|
                        @tasks[i].disabled!
                        @tasks[i].enhance { @recorder.called }
                    end
                    @recorder.should_receive(:called).never

                    @runner.invoke_parallel(@tasks.shuffle)
                end

                it 'still considers the dependencies of a disabled task' do
                    2.times { |i| @tasks[i + 1].disabled! }
                    @tasks[0].enhance { @recorder.called }
                    @recorder.should_receive(:called).once

                    @runner.invoke_parallel(@tasks.shuffle)
                end
            end
        end
    end
end
