%%%-------------------------------------------------------------------
%%% @doc
%%% Menthol ERP Main Supervisor
%%% 主监督器，管理所有核心服务进程
%%% 
%%% 监督树结构：
%%% menthol_sup (one_for_one)
%%%   ├── mnesia_manager (permanent)
%%%   ├── model_registry (permanent)
%%%   ├── view_registry (permanent)
%%%   ├── session_manager (permanent)
%%%   └── http_server (transient)
%%% @end
%%%-------------------------------------------------------------------
-module(menthol_sup).
-behaviour(supervisor).

-export([start_link/0]).
-export([init/1]).

-define(SERVER, ?MODULE).

%%%===================================================================
%%% API functions
%%%===================================================================

%% @doc 启动主监督器
-spec start_link() -> {ok, pid()} | {error, term()}.
start_link() ->
    supervisor:start_link({local, ?SERVER}, ?MODULE, []).

%%%===================================================================
%%% Supervisor callbacks
%%%===================================================================

%% @doc 初始化监督器
%% 策略：one_for_one - 某个子进程崩溃只重启该进程
%% 最大重启频率：5次/10秒
-spec init([]) -> {ok, {supervisor:sup_flags(), [supervisor:child_spec()]}}.
init([]) ->
    lager:info("Initializing Menthol Supervisor..."),
    
    SupFlags = #{
        strategy => one_for_one,
        intensity => 5,
        period => 10
    },
    
    ChildSpecs = [
        %% Mnesia数据库管理器 - 第一个启动
        #{
            id => mnesia_manager,
            start => {mnesia_manager, start_link, []},
            restart => permanent,
            shutdown => 5000,
            type => worker,
            modules => [mnesia_manager]
        },
        
        %% 模型注册中心 - 依赖Mnesia
        #{
            id => model_registry,
            start => {model_registry, start_link, []},
            restart => permanent,
            shutdown => 5000,
            type => worker,
            modules => [model_registry]
        },
        
        %% 视图注册中心
        #{
            id => view_registry,
            start => {view_registry, start_link, []},
            restart => permanent,
            shutdown => 5000,
            type => worker,
            modules => [view_registry]
        },
        
        %% 会话管理器
        #{
            id => session_manager,
            start => {session_manager, start_link, []},
            restart => permanent,
            shutdown => 5000,
            type => worker,
            modules => [session_manager]
        }
        
        %% HTTP服务器将在后续阶段添加
        %% #{
        %%     id => http_server,
        %%     start => {http_server, start_link, []},
        %%     restart => transient,
        %%     shutdown => 5000,
        %%     type => worker,
        %%     modules => [http_server]
        %% }
    ],
    
    {ok, {SupFlags, ChildSpecs}}.

%%%===================================================================
%%% Internal functions
%%%===================================================================
