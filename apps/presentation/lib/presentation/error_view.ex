defmodule Presentation.ErrorView do
  @moduledoc false

  def render(_template, assigns), do: assigns[:reason] || "error"
end
