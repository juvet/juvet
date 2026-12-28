defmodule Juvet.Router do
  alias Juvet.{Router, Runner}
  alias Juvet.Router.{Middleware, Route, RouteFinder, RouterFactory}

  defmacro __using__(_opts) do
    quote do
      unquote(prelude())
    end
  end

  defp prelude do
    quote do
      import unquote(__MODULE__)

      Router.State.init(__MODULE__)
      @before_compile unquote(__MODULE__)
    end
  end

  @doc false
  defmacro __before_compile__(env) do
    middlewares = env.module |> Router.State.get_middlewares()
    platforms = env.module |> Router.State.get_platforms()

    quote do
      def __platforms__, do: unquote(Macro.escape(platforms))
      def __middlewares__, do: unquote(Macro.escape(middlewares))
    end
  end

  @doc """
  Routes a Slack block action on its action id. The action id may be a regex,
  which matches any action id it matches.

      action "approve", to: "requests#approve"
      action ~r/^item_\\d+$/, to: "items#show"
  """
  defmacro action(action, options \\ []) do
    quote do
      Router.State.put_route_on_top!(
        __MODULE__,
        Route.new(:action, unquote(action), unquote(options))
      )
    end
  end

  @doc """
  Routes a slash command. `:text` narrows it to a subcommand: a string matches
  the leading words of the text (ignoring case and extra spaces), so
  `"show sent"` matches `/super show sent today`; a list matches when any of
  its entries does; a regex matches the whole trimmed text. Without `:text` the
  route matches any text. Routes match in definition order, so define
  `"show sent"` before `"show"`.

      command "/super", text: "billing", to: "billing#show"
      command "/super", text: "show sent", to: "lists#sent"
      command "/super", text: ["list", "show"], to: "lists#show"
      command "/super", text: ~r/^$/, to: "home#show"
  """
  defmacro command(command, options \\ []) do
    quote do
      Router.State.put_route_on_top!(
        __MODULE__,
        Route.new(:command, unquote(command), unquote(options))
      )
    end
  end

  defmacro event(event, options \\ []) do
    quote do
      Router.State.put_route_on_top!(
        __MODULE__,
        Route.new(:event, unquote(event), unquote(options))
      )
    end
  end

  defmacro include(module, options \\ []) do
    quote do
      Router.State.put_middleware!(
        __MODULE__,
        Middleware.new(unquote(module), unquote(options))
      )
    end
  end

  @doc """
  Routes a message shortcut (a Slack `message_action` payload) on its callback
  id. The message it was used on is in the payload, next to the `trigger_id`:
  `request.raw_params["payload"]["message"]`.

      message_action "create_item", to: "items#new"
  """
  defmacro message_action(callback_id, options \\ []) do
    quote do
      Router.State.put_route_on_top!(
        __MODULE__,
        Route.new(:message_action, unquote(callback_id), unquote(options))
      )
    end
  end

  defmacro oauth(phase, options \\ []) do
    quote do
      Router.State.put_route_on_top!(
        __MODULE__,
        Route.new(:oauth, unquote(phase), unquote(options))
      )
    end
  end

  defmacro option_load(action_id, options \\ []) do
    quote do
      Router.State.put_route_on_top!(
        __MODULE__,
        Route.new(:option_load, unquote(action_id), unquote(options))
      )
    end
  end

  defmacro middleware(do: block) do
    quote do
      unquote(block)
    end
  end

  defmacro platform(platform, do: block) do
    quote do
      platform = Router.State.put_platform!(__MODULE__, unquote(platform))
      Router.State.put_default_routes_on_top!(__MODULE__, platform)

      unquote(block)
    end
  end

  @doc """
  Routes a global shortcut (a Slack `shortcut` payload) on its callback id.
  Global shortcuts are not tied to a channel, so `request.params.channel_id` is
  `nil`.

      shortcut "create_item", to: "items#new"
  """
  defmacro shortcut(callback_id, options \\ []) do
    quote do
      Router.State.put_route_on_top!(
        __MODULE__,
        Route.new(:shortcut, unquote(callback_id), unquote(options))
      )
    end
  end

  defmacro view_closed(callback_id, options \\ []) do
    quote do
      Router.State.put_route_on_top!(
        __MODULE__,
        Route.new(:view_closed, unquote(callback_id), unquote(options))
      )
    end
  end

  defmacro view_submission(callback_id, options \\ []) do
    quote do
      Router.State.put_route_on_top!(
        __MODULE__,
        Route.new(:view_submission, unquote(callback_id), unquote(options))
      )
    end
  end

  def exists?(mod) do
    Keyword.has_key?(mod.__info__(:functions), :__platforms__)
  rescue
    UndefinedFunctionError -> false
  end

  def find_middleware(middlewares, opts \\ [])

  def find_middleware(middlewares, partial: true) do
    middlewares
    |> Enum.filter(fn %{partial: partial} -> partial != false end)
    |> case do
      [_ | _] = partial_middleware -> {:ok, partial_middleware}
      [] -> {:error, :no_middleware}
    end
  end

  def find_middleware(middlewares, _opts) do
    case middlewares do
      [_ | _] = middlwares -> {:ok, middlwares}
      [] -> {:error, :no_middleware}
    end
  end

  def find_path(router, platform, type, route) do
    router
    |> find_platform(platform)
    |> RouterFactory.find_path(type, route)
  end

  def find_route(router, request, opts \\ []) do
    RouteFinder.find(platforms(router), request, opts)
  end

  defdelegate route(path, context), to: Runner

  def middlewares(router) do
    case Code.ensure_compiled(router) do
      {:module, _} -> router.__middlewares__()
      {:error, _} -> []
    end
  end

  def platforms(router) do
    router.__platforms__()
  end

  def find_platform(router, platform) do
    router
    |> platforms()
    |> Enum.find(fn %Juvet.Router.Platform{platform: p} -> p == platform end)
  end

  # Behaviour
  @callback new(atom()) :: struct()

  @callback find_path(%{platform: Juvet.Router.Platform.t()}, term(), term()) ::
              {:ok, binary()} | {:error, term()}

  @callback find_route(
              %{platform: Juvet.Router.Platform.t()},
              Juvet.Router.Request.t(),
              keyword()
            ) ::
              {:ok, Juvet.Router.Route.t()} | {:error, term()}

  @callback get_default_routes() :: {:ok, list(Juvet.Router.Route.t())} | {:error, term()}

  @callback handle_route(%{platform: Juvet.Router.Platform.t()}) ::
              {:ok, map()} | {:error, term() | map()}

  @callback request_format(Juvet.Router.Request.t()) :: {:ok, atom()} | {:error, term()}

  @callback validate(Juvet.Router.Platform.t()) ::
              {:ok, Juvet.Router.Platform.t()} | {:error, term()}

  @callback validate_route(
              %{platform: Juvet.Router.Platform.t()},
              Juvet.Router.Route.t(),
              keyword()
            ) ::
              {:ok, Juvet.Router.Route.t()} | {:error, term()}
end
