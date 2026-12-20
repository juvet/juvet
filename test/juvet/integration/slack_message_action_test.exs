defmodule Juvet.Integration.SlackMessageActionTest do
  use ExUnit.Case, async: true
  use Juvet.PlugHelpers
  use Juvet.SlackRequestHelpers

  defmodule MyRouter do
    use Juvet.Router

    platform :slack do
      message_action("create_item", to: "juvet.integration.slack_message_action_test.test#create")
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
        type: "message_action",
        callback_id: callback_id,
        trigger_id: "TRIGGER",
        response_url: "https://hooks.slack.com/app/T1234/1/abc",
        team: %{id: "T1234", domain: "example"},
        channel: %{id: "C1234", name: "general"},
        user: %{id: "U1234", name: "jimmy"},
        message_ts: "1234567890.123456",
        message: %{type: "message", user: "U5678", ts: "1234567890.123456", text: "Hello"}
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
    assert request.params == %{channel_id: "C1234", team_id: "T1234", user_id: "U1234"}

    assert %{"trigger_id" => "TRIGGER", "message" => %{"text" => "Hello"}} =
             request.raw_params["payload"]
  end

  test "is not routed with another callback id" do
    "something_else" |> fixture() |> post_payload()

    refute_received {:called_controller, _request}
  end
end
