%%%-------------------------------------------------------------------
%%% @doc
%%% Menthol ERP Application
%%% 应用启动模块，负责初始化整个系统
%%% @end
%%%-------------------------------------------------------------------
-module(menthol_app).
-behaviour(application).

-export([start/2, stop/1]).

%%%===================================================================
%%% Application callbacks
%%%===================================================================

%% @doc 启动应用
%% 初始化顺序：
%% 1. 启动主监督器
%% 2. Mnesia将由mnesia_manager自动初始化
-spec start(StartType :: application:start_type(), 
            StartArgs :: term()) ->
    {ok, pid()} | {ok, pid(), State :: term()} | {error, Reason :: term()}.
start(_StartType, _StartArgs) ->
    lager:info("Starting Menthol ERP Framework..."),
    
    %% 启动主监督器
    case menthol_sup:start_link() of
        {ok, Pid} ->
            lager:info("Menthol ERP Framework started successfully"),
            {ok, Pid};
        {error, Reason} ->
            lager:error("Failed to start Menthol: ~p", [Reason]),
            {error, Reason}
    end.

%% @doc 停止应用
-spec stop(State :: term()) -> ok.
stop(_State) ->
    lager:info("Stopping Menthol ERP Framework..."),
    ok.

%%%===================================================================
%%% Internal functions
%%%===================================================================
