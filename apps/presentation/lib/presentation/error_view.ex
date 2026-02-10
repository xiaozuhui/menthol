defmodule Presentation.ErrorView do
  @moduledoc false

  def render(_template, assigns) do
    reason = assigns[:reason]

    cond do
      is_exception(reason) -> Exception.message(reason)
      is_binary(reason) -> reason
      is_nil(reason) -> "error"
      true -> inspect(reason)
    end
  end
end
