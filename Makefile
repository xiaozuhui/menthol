SHELL := /bin/bash

.PHONY: all compile clean test run shell release

all: compile

# 编译项目
compile:
	@echo "Compiling Menthol..."
	@rebar3 compile

# 清理编译文件
clean:
	@echo "Cleaning..."
	@rebar3 clean
	@rm -rf _build ebin log data

# 获取依赖
deps:
	@echo "Fetching dependencies..."
	@rebar3 get-deps

# 运行测试
test:
	@echo "Running tests..."
	@rebar3 eunit
	@rebar3 ct

# 运行集成测试脚本
test-integration: compile
	@echo "Running integration tests..."
	@ERL_LIBS=_build/default/lib ./test_framework.escript

# 代码覆盖率
cover:
	@echo "Running coverage..."
	@rebar3 cover

# 启动Shell
shell:
	@echo "Starting Erlang shell with node name..."
	@rebar3 shell --sname menthol

# 运行应用
run: compile
	@echo "Starting Menthol ERP..."
	@erl -pa _build/default/lib/*/ebin \
		 -config config/sys.config \
		 -args_file config/vm.args \
		 -s menthol

# 创建Release
release:
	@echo "Creating release..."
	@rebar3 release

# 创建生产Release
prod-release:
	@echo "Creating production release..."
	@rebar3 as prod release

# Dialyzer类型检查
dialyzer:
	@echo "Running Dialyzer..."
	@rebar3 dialyzer

# 代码风格检查
xref:
	@echo "Running xref..."
	@rebar3 xref

# 格式化代码
format:
	@echo "Formatting code..."
	@find src -name "*.erl" -exec erl -noshell -eval "case erlfmt:format_file(\"{}\", [write]) of ok -> ok; {error, E} -> io:format(\"Error: ~p~n\", [E]) end" -s init stop \;

# 初始化数据库
init-db: compile
	@echo "Initializing database..."
	@erl -pa _build/default/lib/*/ebin \
		 -config config/sys.config \
		 -noshell \
		 -eval "application:ensure_all_started(menthol), mnesia_manager:create_tables(), init:stop()."

# 查看数据库状态
db-info:
	@echo "Database information..."
	@erl -pa _build/default/lib/*/ebin \
		 -config config/sys.config \
		 -noshell \
		 -eval "application:ensure_all_started(menthol), mnesia:info(), init:stop()."

# 备份数据库
db-backup:
	@echo "Backing up database..."
	@mkdir -p backups
	@erl -pa _build/default/lib/*/ebin \
		 -config config/sys.config \
		 -noshell \
		 -eval "application:ensure_all_started(menthol), mnesia_manager:backup_database(\"backups/backup_$(shell date +%Y%m%d_%H%M%S).mnesia\"), init:stop()."

# 帮助
help:
	@echo "Menthol ERP Makefile Commands:"
	@echo ""
	@echo "  make compile       - 编译项目"
	@echo "  make clean         - 清理编译文件"
	@echo "  make deps          - 获取依赖"
	@echo "  make test          - 运行测试"
	@echo "  make cover         - 运行代码覆盖率测试"
	@echo "  make shell         - 启动交互式Shell"
	@echo "  make run           - 运行应用"
	@echo "  make release       - 创建开发版Release"
	@echo "  make prod-release  - 创建生产版Release"
	@echo "  make dialyzer      - 运行Dialyzer类型检查"
	@echo "  make xref          - 运行交叉引用检查"
	@echo "  make init-db       - 初始化数据库"
	@echo "  make db-info       - 查看数据库信息"
	@echo "  make db-backup     - 备份数据库"
	@echo "  make help          - 显示此帮助信息"
