defmodule Juvet.SlackAPI.Users do
  @moduledoc """
  A wrapper around the users methods on the Slack API.
  """

  use Juvet.SlackAPI.Endpoint

  @doc """
  Lists the conversations a user is in. With a user token it includes the
  private channels and DMs that user can see.

  Returns a map of the Slack response.

  ## Example

  %{
    ok: true,
    channels: [%{id: "G0PRIVATE1", name: "leadership", is_private: true}],
    response_metadata: %{next_cursor: ""}
  } = Juvet.SlackAPI.Users.conversations(%{token: token, types: "private_channel,mpim"})
  """
  @spec conversations(map()) :: {:ok, map()} | {:error, map()}
  def conversations(options \\ %{}), do: request_and_render("users.conversations", options)

  @doc """
  Requests information on a specific user.

  Returns a map of the Slack response.

  ## Example

  %{
    ok: true,
    user: {
      id: "U123456"
    }
  } = Juvet.SlackAPI.Users.info(%{token: token, user: user})
  """

  @spec info(map()) :: {:ok, map()} | {:error, map()}
  def info(options \\ %{}), do: request_and_render("users.info", options)

  @doc """
  Lists all users on a team.

  Returns a map of the Slack response.

  ## Example

  %{
    ok: true,
    members: [
      %{
        id: "U1234",
        team_id: "T12345",
        deleted: false,
        name: "Jimmy Page",
        profile: %{}
      }
    ]
  } = Juvet.SlackAPI.Ysers.list(%{token: token, limit: 20})
  """
  @spec list(map()) :: {:ok, map()} | {:error, map()}
  def list(options \\ %{}), do: request_and_render("users.list", options)
end
