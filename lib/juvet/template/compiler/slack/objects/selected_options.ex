defmodule Juvet.Template.Compiler.Slack.Objects.SelectedOptions do
  @moduledoc false

  # Builds an element's initial option(s) from options marked `selected:`,
  # so a template marks the option itself instead of repeating it under
  # `initial_option`/`initial_options`.
  #
  #   .option{text: "A", value: "a", selected: true}
  #   .option{text: "B", value: "b", selected: "<%= b_selected? %>"}
  #
  # `true` always selects; a `<%= expr %>` selects when `expr` is truthy at
  # render time.

  alias Juvet.Template.Compiler.Slack

  @eex ~r/\A<%=\s*(.+?)\s*%>\z/s

  @doc false
  # For list slots (checkboxes, multi-selects): every selected option, or nil
  # when none is marked.
  def many(el) do
    case marked(el, :initial_options) do
      [] ->
        nil

      marked ->
        Enum.map(marked, fn
          {:always, option} -> option
          {:when, condition, option} -> if_marker(condition, option)
        end)
    end
  end

  @doc false
  # For single slots (radio buttons, selects): the first selected option, or
  # nil when none is marked.
  def one(el) do
    marked = marked(el, :initial_option)

    if Enum.count(marked, &match?({:always, _}, &1)) > 1 do
      raise ArgumentError,
            "only one option can be selected: true on #{el.element}#{location(el)}"
    end

    marked
    |> Enum.reverse()
    |> Enum.reduce(nil, fn
      {:always, option}, _later -> option
      {:when, condition, option}, later -> if_single_marker(condition, option, later)
    end)
  end

  defp marked(%{children: children} = el, slot) do
    options = children |> Map.get(:options) |> List.wrap()
    marked = options |> Enum.flat_map(&marking/1)

    if marked != [] and Map.has_key?(children, slot) do
      raise ArgumentError,
            "use either selected: or initial_options/initial_option on #{el.element}, " <>
              "not both#{location(el)}"
    end

    marked
  end

  defp marked(_el, _slot), do: []

  defp marking(%{element: :option, attributes: %{selected: selected}} = option) do
    case selected do
      true ->
        [{:always, Slack.compile_element(option)}]

      false ->
        []

      nil ->
        []

      value when is_binary(value) ->
        [{:when, condition!(value, option), Slack.compile_element(option)}]
    end
  end

  defp marking(%{element: :option}), do: []

  defp marking(%{node_type: type} = node) when type in [:for_loop, :if_block] do
    if node |> nested_options() |> Enum.any?(&Map.has_key?(&1.attributes, :selected)) do
      raise ArgumentError,
            "selected: is not supported on an option inside a for or if block; " <>
              "use initial_options/initial_option instead#{location(node)}"
    end

    []
  end

  defp marking(_node), do: []

  defp nested_options(%{node_type: :for_loop, body: body}), do: Enum.flat_map(body, &nested/1)

  defp nested_options(%{node_type: :if_block} = node),
    do: Enum.flat_map((node.then_body || []) ++ (node.else_body || []), &nested/1)

  defp nested(%{element: :option} = option), do: [option]
  defp nested(%{node_type: _} = node), do: nested_options(node)
  defp nested(_node), do: []

  defp condition!(value, option) do
    case Regex.run(@eex, value) do
      [_, condition] ->
        condition

      nil ->
        raise ArgumentError,
              "selected: takes true, false or <%= expression %>, got #{inspect(value)}" <>
                location(option)
    end
  end

  defp if_marker(condition, option),
    do: %{__if__: true, condition: condition, then_body: [option], else_body: nil}

  defp if_single_marker(condition, option, otherwise),
    do: %{__if_single__: true, condition: condition, then: option, else: otherwise}

  defp location(%{line: line, column: col}), do: " (line #{line}, column #{col})"
  defp location(_), do: ""
end
