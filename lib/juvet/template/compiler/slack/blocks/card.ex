defmodule Juvet.Template.Compiler.Slack.Blocks.Card do
  @moduledoc false

  alias Juvet.Template.Compiler.Slack
  alias Juvet.Template.Compiler.Slack.Objects.Text

  import Juvet.Template.Compiler.Encoder.Helpers, only: [maybe_put: 3]

  @text_fields [:title, :subtitle, :body, :subtext]

  def compile(%{element: :card, attributes: attrs} = el) do
    Enum.reduce(@text_fields, %{type: "card"}, &maybe_put(&2, &1, text(attrs[&1])))
    |> maybe_put(:block_id, attrs[:block_id])
    |> maybe_put(:icon, child(el, :icon))
    |> maybe_put(:slack_icon, slack_icon(attrs[:slack_icon]))
    |> maybe_put(:hero_image, child(el, :hero_image))
    |> maybe_put(:actions, actions(el))
  end

  defp actions(%{children: %{actions: actions}}) when is_list(actions),
    do: Enum.map(actions, &Slack.compile_element/1)

  defp actions(%{children: %{actions: %{} = action}}), do: [Slack.compile_element(action)]
  defp actions(_el), do: nil

  defp child(%{children: %{} = children}, key) do
    case Map.get(children, key) do
      %{} = child -> Slack.compile_element(child)
      _missing -> nil
    end
  end

  defp child(_el, _key), do: nil

  defp slack_icon(nil), do: nil
  defp slack_icon(name), do: %{type: "icon", name: to_string(name)}

  defp text(nil), do: nil
  defp text(%{text: text} = attrs), do: Text.compile(text, attrs)
  defp text(text), do: Text.compile(text, %{})
end
