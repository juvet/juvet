defmodule Juvet.Integration.SlackShortcutTest do
  use ExUnit.Case, async: true
  use Juvet.PlugHelpers
  use Juvet.SlackRequestHelpers

  defmodule MyRouter do
    use Juvet.Router

    platform :slack do
      shortcut("create_item", to: "juvet.integration.slack_shortcut_test.test#create")
    end
  end

  defmodule TestController do
    def create(%{pid: pid, request: request} = context) do
      send(pid, {:called_controller, request})

      {:ok, context}
    end
  end

  defp fixture(callback_id) do
    payload =
      Jason.encode!(%{
        type: "shortcut",
        callback_id: callback_id,
        trigger_id: "TRIGGER",
        team: %{id: "T1234", domain: "example"},
        user: %{id: "U1234", username: "jimmy", team_id: "T1234"}
      })

    %{"payload" => payload}
  end

  defp post_payload(params) do
    signing_secret = generate_slack_signing_secret()

    request!(
      :post,
      "/slack/actions",
      params,
      slack_headers(params, signing_secret),
      context: %{pid: self()},
      configuration: [
        router: MyRouter,
        slack: [signing_secret: signing_secret]
      ]
    )
  end

  test "is routed on its callback id" do
    conn = "create_item" |> fixture() |> post_payload()

    assert conn.status == 200
    # Request was successful and will not continue in the request chain
    assert conn.halted

    assert_received {:called_controller, request}
    assert request.params == %{channel_id: nil, team_id: "T1234", user_id: "U1234"}
    assert %{"trigger_id" => "TRIGGER"} = request.raw_params["payload"]
  end

  test "is not routed with another callback id" do
    "something_else" |> fixture() |> post_payload()

    refute_received {:called_controller, _request}
  end
end
