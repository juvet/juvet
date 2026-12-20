![juvet logo](https://github.com/juvet/juvet/blob/main/logo.svg)

> The MVC framework for chat apps built on a platform designed for communication systems.

**THIS IS A WORK IN PROGRESS AND NOT READY FOR ANYTHING REAL YET**

## DESCRIPTION

Build chat bot applications for the major chat bot application platforms using familiar model-view-controller architecture patterns that developers have been using for decades.

Juvet is an application framework that includes everything you need to build a chat application for all the major messaging platforms including:

* [Slack RTM](https://api.slack.com/rtm)
* [Slack Events API](https://api.slack.com/events-api)
* [Slack Incoming Webhook](https://api.slack.com/incoming-webhooks) (coming soon)
* [Amazon Alexa](https://developer.amazon.com/)
* [Facebook Messenger](https://developers.facebook.com/docs/messenger-platform/)
* [Twillio SMS](https://www.twilio.com/docs/sms)
* Custom...

Juvet offers all the features you need to build a scalable and maintainable chat application, including

* API Wrappers
* Message Queuing
* Middleware and Plugins
* Conversation Support
* NLP Support
* more to come...

The [ROADMAP](./ROADMAP.md) describes major upcoming features within each release.

## THIS FRAMEWORK IS AVAILABLE FOR SPONSORSHIP :open_hands:

This repository is available for sponsorship via [GitHub Sponsors](https://github.com/sponsors) at https://github.com/sponsors/jwright.

If you or your company will benefit from a well-maintained and easy to use chat application framework, please consider a [sponsorship](https://github.com/sponsors/jwright). Your sponsorship will help with this development.

Thank you for the support! :heartbeat:

## SUPPORTED VERSIONS

Juvet requires **Elixir ~> 1.15** and **Erlang/OTP 25+**.

Every change is tested in CI against two version pairs:

* the oldest supported pair (Elixir 1.15 / OTP 25), so the declared floor is always proven to work
* the latest stable pair (currently Elixir 1.19 / OTP 28), with `--warnings-as-errors`, so consumers on newer Elixir never see compiler warnings from Juvet

Raising the Elixir floor is considered a breaking change; it will only happen in a new minor version and will be called out in the [CHANGELOG](CHANGELOG.md).

## INSTALLATION

* Add the Juvet dependencies to your `mix.exs` file

```
# mix.exs

def deps do
  [{:juvet, "~> 0.0.1"}]
end
```

* Install the depedencies

```
mix deps.get
```

* Ensure Juvet is started before your application

```
# mix.exs

def application do
  [extra_applications: [:juvet]]
end
```

## USAGE

### Initial Processes

When Juvet starts, the following is what that process tree should look like.

```asciidoc
                                            +------------------+     +-------------------+
                                            |                  |-----| ViewStateRegistry |
                                         +--| ViewStateManager |     +-------------------+
                                         |  |                  |     +---------------------+
                                         |  +------------------+-----| ViewStateSupervisor |
  +---------------+    +--------------+--+  +----------------+       +---------------------+
  |               |    |              |     |                |
  |     Juvet     |----|  BotFactory  |-----| Superintendent |
  | (application) |    |              |     |                |
  |               |    +--------------+--+  +----------------+
  +---------------+                      |  +-------------------+
                                         |  |                   |
                                         +--| FactorySupervisor |
                                            |                   |
                                            +-------------------+
                                             |                 |
                                             |                 |
                                      +---------------+ +---------------+
                                      |               | |               |
                                      | BotSupervisor | | BotSupervisor |
                                      |               | |               |
                                      +---------------+ +---------------+
                                               |                |
                                               |                |
                                            +-----+          +-----+
                                            | Bot |          | Bot |
                                            +-----+          +-----+

  ```

  * **Juvet** - Application that starts the `Juvet.BotFactory` supervisor
  * **BotFactory** - Supervisor that starts the `Juvet.Superintendent` and `Juvet.ViewStateManager` processes.
  * **ViewStateManager** - Supervisor that can manage the storage of any arbitray piece of data for
                           a given set of keys. Starts the `Juvet.ViewStateRegistry` and a dynamic supervisor
                           for `Juvet.ViewState` processes.
  * **ViewStateRegistry** - Server to act as a registry service to convert keys (as Tuples) into pids in order
                            to identify `Juvet.ViewState` processes.
  * **Superintdendent** - The brains of the operation. Process checks the validity of the
                          configuration and if it is configured correctly, it starts
                          the `Juvet.Endpoint` process and the `Juvet.FactorySupervisor`
  * **FactorySupervisor** - Supervisor over all of the `Juvet.BotSupervisor` processes.
  * **BotSupervisor** - Supervisor over one `Juvet.Bot` process as well as any additional
                        supporting processes (like `Juvet.Receivers.SlackRTMReceiver`)
  * **Bot** - Receives messages from the chat providers. It is responsible for processing messages and generating responses

### Configuration

You need to tell Juvet what bot module should be created when a new connection is made. You can do that with the following configuration.

```
# config/config.exs

config :juvet,
  bot: MyBot,
  slack: [
    actions_endpoint: "/slack/actions",
    commands_endpoint: "/slack/commands",
    events_endpoint: "/slack/events",
    options_load_endpoint: "/slack/options"
  ]
```

#### JSON and HTTP client

Juvet encodes and decodes JSON with [Jason](https://hex.pm/packages/jason) and calls Slack with [Req](https://hex.pm/packages/req) by default. Both can be swapped:

```
# config/config.exs

config :juvet, :json_library, Jason
config :juvet, :http_client, Juvet.HTTPClient.Req
```

`:json_library` takes any module with `encode!/1`, `decode/2` and `decode!/2`. `:http_client` takes any module that implements the `Juvet.HTTPClient` behaviour.

Options for the default client are passed straight to Req. For example, to stub Slack in your tests with `Req.Test`:

```
# config/test.exs

config :juvet, Juvet.HTTPClient.Req, plug: {Req.Test, Juvet.HTTPClient}
```

### Mount Router

The client application that is using Juvet can use the router from your client application. You just need to mount the `Juvet.Plug`.

#### Mounting in Phoenix

The router can be mounted inside the Phoenix endpoint by just adding:

```
# lib/my_phoenix_app_web/endpoint.ex

defmodule MyPhoenixAppWeb.Endpoint do
  use Phoenix.Endpoint, otp_app: :my_phoenix_app

  # ...

  plug Juvet.Plug
end
```

### Slack

#### Authorizing with your Slack app

Juvet handles the Slack OAuth v2 ("Add to Slack") flow. Configure the endpoints and your Slack app credentials:

```elixir
config :juvet,
  router: MyRouter,
  slack: [
    oauth_request_endpoint: "/auth/slack",
    oauth_callback_endpoint: "/auth/slack/callback",
    client_id: System.fetch_env!("SLACK_CLIENT_ID"),
    client_secret: System.fetch_env!("SLACK_CLIENT_SECRET"),
    redirect_uri: "https://example.com/auth/slack/callback",
    scope: "chat:write,commands"
  ]
```

Then route the results in your router:

```elixir
platform :slack do
  oauth("success", to: "my_app.slack#oauth_success")
  oauth("error", to: "my_app.slack#oauth_error")
end
```

Visiting the request endpoint redirects to Slack. The success action receives the token response as `context.auth_response`. The error action receives `context.error`.

Juvet sends a random `state` to Slack and stores it in a signed, HttpOnly cookie scoped to the callback endpoint. The callback checks that the `state` Slack sends back matches the cookie. If it doesn't, the request goes to the error action with `context.error` set to `:invalid_state`. This protects the flow against CSRF and login injection.

The cookie is signed with the conn's `secret_key_base`, which Phoenix endpoints already set, so a Phoenix app needs no extra configuration. Without a `secret_key_base` (or to use a separate secret), set `state_secret: System.fetch_env!("SLACK_STATE_SECRET")` in the `slack` configuration and generate it with `mix phx.gen.secret` or `openssl rand -base64 48`. Don't reuse a secret from your Slack app, such as the signing secret.

Once you have the bot access token for your team, you are ready to go.

#### Connecting to your Slack app

Once you have a bot access token for your team, you can connect to Slack via:

```
{:ok, bot} = Juvet.create_bot("MyBot")
```

#### Handling events from Slack

You can handle messages from Slack by overriding the `handle_event/3` function on your bot. This function can use pattern matching in order to handle various events from Slack.

```
defmodule MyBot do
  use Juvet.Bot

  def handle_event(platform, %{type: "message"} = message, state) do
    # Add your logic here on how to handle a message event

    {:ok, state}
  end

  def handle_event(platform, %{type: "file_created"} = message, state) do
    # Add your logic here on how to handle a file_created event

    {:ok, state}
  end
end
```

#### Handling shortcuts from Slack

Route global shortcuts with `shortcut` and message shortcuts with `message_action`, using the callback ID you gave the shortcut in your Slack app:

```elixir
platform :slack do
  shortcut("create_item", to: "my_app.items#new")
  message_action("create_item_from_message", to: "my_app.items#new_from_message")
end
```

Both arrive at your `actions_endpoint`, which should be the Request URL under Interactivity & Shortcuts in your Slack app. The action finds the user and team in `request.params`, and the rest of the payload, such as the `trigger_id` for opening a modal, in `request.raw_params["payload"]`.

A message shortcut also has the `channel_id` in `request.params` and the `message` in the payload. Global shortcuts are not tied to a channel, so their `channel_id` is `nil`.

Like other routes, they accept an `:if` option with a function that takes the request.

#### Sending messages to Slack

You can send messages back to Slack from your bot by overridding the `send_message/3` function on your bot. The second argument (`state`) should contain an (`id`) key which will be used to send the message to the correct team.

```
defmodule MyBot do
  use Juvet.Bot

  def handle_event(platform, %{type: "message", text: "Hello"} = message, %{id: id, channel: channel} = state) do
    send_message(platform, state, %{type: "message", channel: channel, message: "Right back at cha!"})

    {:ok, state}
  end
end
```

## DOCUMENTATION

### Connecting to a platform

### Receiving messages

### Responding to messages

## TESTING

You can run the tasks with the standard mix command:

```
mix test
```

### Re-recording responses

You can re-record the responses from Slack with the following mix command:

```
MIX_ENV=test mix record token:<slack token here> channel:<slack channel id here> text:"<Welcome from Juvet!>" ts:<valid message timestamp here> user:<slack user id here> users:<slack user id here>,<another slack user id here>
```

You can record the casettes for just one method by adding a `method` parameter above (i.e. `method:chat.update`) and it will just re-record that one method.

You can create a Slack token for any of your teams by visiting the `OAuth & Permissions` area in your [Slack API Apps](https://api.slack.com/apps).

## COMMUNITY

### Contributing

1. Clone the repository `git clone https://github.com/juvet/juvet`
1. Create a feature branch `git checkout -b my-awesome-feature`
1. Codez!
1. Commit your changes (small commits please)
1. Push your new branch `git push origin my-awesome-feature`
1. Create a pull request `hub pull-request -b juvet:main -h juvet:my-awesome-feature`

## Copyright and License

Copyright (c) 2018, Jamie Wright.

Juvet source code is licensed under the [MIT License](LICENSE.md).
