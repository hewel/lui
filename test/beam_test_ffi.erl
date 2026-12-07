-module(beam_test_ffi).

-export([
    ets_tables/0,
    process_dict_keys/0,
    collect_messages/1,
    send_self/1,
    spawn_two_and_await/2,
    run_in_spawned_process/1,
    throw_invalid_utf8/0,
    error_invalid_utf8_gleam_panic/0,
    exit_shutdown/0,
    capture_exit/1,
    is_valid_utf8/1
]).

ets_tables() ->
    lists:sort(ets:all()).

process_dict_keys() ->
    lists:sort([K || {K, _V} <- erlang:get()]).

send_self(Msg) ->
    self() ! {beam_test_msg, Msg},
    nil.

collect_messages(ExpectedCount) ->
    collect_loop(ExpectedCount, []).

collect_loop(0, Acc) ->
    lists:reverse(Acc);
collect_loop(N, Acc) ->
    receive
        {beam_test_msg, Msg} ->
            collect_loop(N - 1, [Msg | Acc])
    after 2000 ->
        lists:reverse(Acc)
    end.

spawn_two_and_await(FunA, FunB) ->
    Parent = self(),
    RefA = make_ref(),
    RefB = make_ref(),
    spawn_link(fun() -> Parent ! {RefA, FunA()} end),
    spawn_link(fun() -> Parent ! {RefB, FunB()} end),
    ResA = receive {RefA, A} -> A after 5000 -> error(timeout_a) end,
    ResB = receive {RefB, B} -> B after 5000 -> error(timeout_b) end,
    {ResA, ResB}.

run_in_spawned_process(Fun) ->
    Parent = self(),
    Ref = make_ref(),
    spawn_link(fun() -> Parent ! {Ref, Fun()} end),
    receive
        {Ref, Res} -> Res
    after 5000 ->
        error(timeout_spawn)
    end.

throw_invalid_utf8() ->
    throw(<<255, 254>>).

error_invalid_utf8_gleam_panic() ->
    erlang:error(#{gleam_error => panic, message => <<255, 254>>}).

exit_shutdown() ->
    erlang:exit(shutdown).

capture_exit(Fun) ->
    try
        _ = Fun(),
        {error, <<"did not exit">>}
    catch
        exit:Reason ->
            {ok, atom_to_binary(Reason, utf8)}
    end.

is_valid_utf8(Bin) when is_binary(Bin) ->
    unicode:characters_to_binary(Bin) =:= Bin;
is_valid_utf8(_) ->
    false.
