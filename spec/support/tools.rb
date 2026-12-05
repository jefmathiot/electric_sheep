module Support
  # Required tools are checked on the host running an agent; specs that are
  # not about the check either skip it or, for the others, forget the tools
  # found by previous examples.
  module Tools
    def stub_tool_checks
      ElectricSheep::RequiredTools::Checker.stubs(:ensure!)
    end
  end
end

module Minitest
  class Test
    include Support::Tools

    def before_setup
      ElectricSheep::RequiredTools::Checker.reset!
      super
    end
  end
end
