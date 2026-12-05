require 'spec_helper'

describe ElectricSheep::RequiredTools do
  let(:checker) { ElectricSheep::RequiredTools::Checker }

  let(:klazz) do
    Class.new do
      include ElectricSheep::Command

      requires_tools 'age', package: 'age'
      requires_tools 'mysqldump', 'mysql', package: 'mariadb-client'
      requires_tools 'gpg', on: :master
      requires_tools 'sudo', condition: -> { @needs_sudo }

      def initialize
        @needs_sudo = false
      end

      def need_sudo!
        @needs_sudo = true
      end
    end
  end

  describe 'declaring tools' do
    let(:command) { klazz.new }

    it 'defaults to the host of the command' do
      command.required_tools(:host).map(&:name)
             .must_equal %w[age mysqldump mysql]
    end

    it 'keeps the package hints' do
      command.required_tools(:host).map(&:package)
             .must_equal %w[age mariadb-client mariadb-client]
    end

    it 'distinguishes the master' do
      command.required_tools(:master).map(&:name).must_equal %w[gpg]
    end

    it 'honors conditions' do
      command.need_sudo!
      command.required_tools(:host).map(&:name).must_include 'sudo'
    end

    it 'does not leak declarations to other classes' do
      Class.new { include ElectricSheep::Command }
           .tool_declarations.must_be_empty
    end

    it 'inherits the declarations' do
      Class.new(klazz).new.required_tools(:host).size.must_equal 3
    end

    it 'defaults to the master for transports' do
      transport = Class.new do
        include ElectricSheep::Transport

        requires_tools 'rclone'
      end
      transport.tool_declarations.map(&:scope).must_equal [:master]
    end
  end

  describe ElectricSheep::RequiredTools::Checker do
    def tools(*names)
      names.map { |n| ElectricSheep::RequiredTools::Tool.new(n, nil, :host) }
    end

    let(:executor) { mock }

    it 'checks all the tools with a single exec' do
      executor.expects(:exec).once.with do |script|
        script == 'command -v age >/dev/null 2>&1 || echo age; ' \
                  'command -v tar >/dev/null 2>&1 || echo tar'
      end.returns(out: '', err: '', exit_status: 0)
      checker.ensure!(tools('age', 'tar'), executor, 'db-server')
    end

    it 'does nothing without tools' do
      checker.ensure!([], executor, 'db-server')
    end

    it 'remembers the tools found, per host' do
      executor.expects(:exec).twice.returns(out: '', exit_status: 0)
      checker.ensure!(tools('age'), executor, 'one')
      checker.ensure!(tools('age'), executor, 'one')
      checker.ensure!(tools('age'), executor, 'two')
    end

    it 'only checks the tools not yet found' do
      executor.expects(:exec).with { |s| s.include?('age') }
              .returns(out: '', exit_status: 0)
      executor.expects(:exec).with { |s| s.include?('tar') && !s.include?('age') }
              .returns(out: '', exit_status: 0)
      checker.ensure!(tools('age'), executor, 'one')
      checker.ensure!(tools('age', 'tar'), executor, 'one')
    end

    it 'does not remember missing tools' do
      executor.expects(:exec).twice.returns(out: 'age', exit_status: 0)
      2.times do
        proc { checker.ensure!(tools('age'), executor, 'one') }
          .must_raise ElectricSheep::SheepException
      end
    end

    it 'reports a missing tool with its package' do
      executor.stubs(:exec).returns(out: 'age', exit_status: 0)
      tool = ElectricSheep::RequiredTools::Tool.new('age', 'age', :host)
      error = proc { checker.ensure!([tool], executor, 'db-server') }
              .must_raise ElectricSheep::SheepException
      error.message.must_equal 'Missing tool "age" on host "db-server" ' \
                               '(Debian/Ubuntu package: age)'
    end

    it 'reports all the missing tools at once, grouped by package' do
      executor.stubs(:exec).returns(out: "mysqldump\nmysql\nzstd",
                                    exit_status: 0)
      list = [
        ElectricSheep::RequiredTools::Tool.new('mysqldump', 'mariadb-client'),
        ElectricSheep::RequiredTools::Tool.new('mysql', 'mariadb-client'),
        ElectricSheep::RequiredTools::Tool.new('zstd', nil)
      ]
      error = proc { checker.ensure!(list, executor, 'h') }
              .must_raise ElectricSheep::SheepException
      error.message.must_equal(
        'Missing tools "mysqldump", "mysql" on host "h" ' \
        '(Debian/Ubuntu package: mariadb-client); ' \
        'Missing tool "zstd" on host "h"'
      )
    end

    it 'lets the original error surface if the check cannot run' do
      executor.expects(:exec).raises(RuntimeError, 'connection lost')
      checker.ensure!(tools('age'), executor, 'one')
    end

    it 'ignores a failing check' do
      executor.expects(:exec).returns(out: '', err: 'boom', exit_status: 1)
      checker.ensure!(tools('age'), executor, 'one')
    end

    it 'escapes the tool names' do
      executor.expects(:exec).with { |s| s.include?('command -v a\;b ') }
              .returns(out: '', exit_status: 0)
      checker.ensure!(tools('a;b'), executor, 'one')
    end

    it 'checks tools on the local machine for real' do
      checker.ensure!(tools('sh'), ElectricSheep::Spawn, 'localhost')
      error = proc do
        checker.ensure!(tools('no-such-tool-xyz'), ElectricSheep::Spawn, 'x')
      end.must_raise ElectricSheep::SheepException
      error.message.must_equal 'Missing tool "no-such-tool-xyz" on host "x"'
    end
  end

  describe 'on the master' do
    it 'checks the tools locally' do
      checker.expects(:ensure!).with(
        [ElectricSheep::RequiredTools::Tool.new('gpg', 'gnupg', :master, nil)],
        ElectricSheep::Spawn, 'localhost'
      )
      ElectricSheep::RequiredTools.ensure_on_master!('gpg', package: 'gnupg')
    end
  end
end
