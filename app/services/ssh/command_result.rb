module Ssh
  CommandResult = Data.define(:successful, :stdout, :stderr, :exit_code) do
    def success?
      successful
    end
  end
end
