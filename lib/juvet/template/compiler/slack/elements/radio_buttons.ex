defmodule Juvet.Template.Compiler.Slack.Elements.RadioButtons do
  @moduledoc false

  alias Juvet.Template.Compiler.Slack
  alias Juvet.Template.Compiler.Slack.Objects.{ConfirmationDialog, SelectedOptions}
  import Juvet.Template.Compiler.Encoder.Helpers, only: [maybe_put: 3]

  def compile(%{element: :radio_buttons, attributes: attrs} = el) do
    %{type: "radio_buttons"}
    |> maybe_put(:action_id, attrs[:action_id])
    |> put_options(el)
    |> put_initial_option(el)
    |> maybe_put(:focus_on_load, attrs[:focus_on_load])
    |> maybe_put(:confirm, compile_confirm(el))
  end

  defp put_options(map, %{children: %{options: options}})
       when is_list(options) or is_map(options),
       do: Map.put(map, :options, Enum.map(List.wrap(options), &Slack.compile_element/1))

  defp put_options(map, %{children: %{options: %{} = option}}),
    do: Map.put(map, :options, [Slack.compile_element(option)])

  defp put_options(map, _), do: map

  defp put_initial_option(map, el) do
    case SelectedOptions.one(el) do
      nil -> put_written_initial_option(map, el)
      selected -> Map.put(map, :initial_option, selected)
    end
  end

  defp put_written_initial_option(map, %{
         children: %{initial_option: [%{node_type: :if_block} = if_block]}
       }),
       do: Map.put(map, :initial_option, Slack.compile_single_if(if_block))

  defp put_written_initial_option(map, %{children: %{initial_option: opt}}) when is_map(opt),
    do: Map.put(map, :initial_option, Slack.compile_element(opt))

  defp put_written_initial_option(map, _), do: map

  defp compile_confirm(%{children: %{confirm: confirm}}),
    do: ConfirmationDialog.compile(confirm)

  defp compile_confirm(_), do: nil
end
