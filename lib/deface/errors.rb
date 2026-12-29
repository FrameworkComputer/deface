module Deface
  class DefaceError < StandardError; end

  class NotSupportedError < DefaceError; end

  class PrecompileError < DefaceError; end
end
