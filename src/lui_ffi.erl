-module(lui_ffi).

-export([
    unsafe_coerce/1,
    next_uid/0,
    try_call/1,
    now_ms/0,
    is_decoded_json_term/1,
    is_portable_json_term/1,
    parse_wire/1,
    canonicalize_portable_json/1
]).

-define(MAX_SAFE_INT, 9007199254740991).
-define(MIN_SAFE_INT, -9007199254740991).

unsafe_coerce(X) ->
    X.

next_uid() ->
    erlang:unique_integer([positive, monotonic]).

now_ms() ->
    erlang:system_time(millisecond).

try_call(Fun) ->
    try Fun() of
        Val -> {ok, Val}
    catch
        error:#{gleam_error := _, message := Msg} when is_binary(Msg) ->
            case is_valid_utf8(Msg) of
                true -> {error, Msg};
                false -> {error, <<"runtime error">>}
            end;
        error:Reason when is_atom(Reason) ->
            {error, atom_to_binary(Reason, utf8)};
        error:_ ->
            {error, <<"runtime error">>};
        throw:Msg when is_binary(Msg) ->
            case is_valid_utf8(Msg) of
                true -> {error, Msg};
                false -> {error, <<"thrown error">>}
            end;
        throw:_ ->
            {error, <<"thrown error">>}
    end.

is_decoded_json_term(Term) ->
    check_json_term(Term, false).

is_portable_json_term(Term) ->
    check_json_term(Term, true).

check_json_term(null, _RequireSafeInt) ->
    true;
check_json_term(true, _RequireSafeInt) ->
    true;
check_json_term(false, _RequireSafeInt) ->
    true;
check_json_term(F, _RequireSafeInt) when is_float(F) ->
    true;
check_json_term(I, true) when is_integer(I) ->
    I >= ?MIN_SAFE_INT andalso I =< ?MAX_SAFE_INT;
check_json_term(I, false) when is_integer(I) ->
    try
        _ = erlang:float(I),
        true
    catch
        error:_ -> false
    end;
check_json_term(B, _RequireSafeInt) when is_binary(B) ->
    is_valid_utf8(B);
check_json_term(L, RequireSafeInt) when is_list(L) ->
    check_json_list(L, RequireSafeInt);
check_json_term(M, RequireSafeInt) when is_map(M) ->
    check_json_map(maps:iterator(M), RequireSafeInt);
check_json_term(_, _RequireSafeInt) ->
    false.

check_json_list([], _RequireSafeInt) ->
    true;
check_json_list([H | T], RequireSafeInt) ->
    case check_json_term(H, RequireSafeInt) of
        true -> check_json_list(T, RequireSafeInt);
        false -> false
    end;
check_json_list(_, _RequireSafeInt) ->
    false.

check_json_map(Iter, RequireSafeInt) ->
    case maps:next(Iter) of
        none ->
            true;
        {K, V, NextIter} ->
            case is_binary(K) andalso is_valid_utf8(K) andalso check_json_term(V, RequireSafeInt) of
                true -> check_json_map(NextIter, RequireSafeInt);
                false -> false
            end
    end.

is_valid_utf8(Bin) ->
    unicode:characters_to_binary(Bin) =:= Bin.

parse_wire(Raw) when is_binary(Raw) ->
    case is_valid_utf8(Raw) of
        false ->
            {error, <<"invalid JSON">>};
        true ->
            Decoders = #{
                object_finish => fun(Acc, OldAcc) ->
                    {maps:from_list(lists:reverse(Acc)), OldAcc}
                end
            },
            try json:decode(Raw, ok, Decoders) of
                {Value, _Acc, <<>>} ->
                    {ok, Value};
                {_Value, _Acc, _Rest} ->
                    {error, <<"invalid JSON">>}
            catch
                error:_ ->
                    {error, <<"invalid JSON">>}
            end
    end;
parse_wire(_) ->
    {error, <<"invalid JSON">>}.

canonicalize_portable_json(Raw) when is_binary(Raw) ->
    case parse_wire(Raw) of
        {ok, Term} ->
            case is_portable_json_term(Term) of
                true ->
                    {ok, json:encode(Term, fun encode_canonical_value/2)};
                false ->
                    {error, <<"wire shape mismatch">>}
            end;
        {error, _} ->
            {error, <<"wire shape mismatch">>}
    end;
canonicalize_portable_json(_) ->
    {error, <<"wire shape mismatch">>}.

encode_canonical_value(null, _Enc) ->
    <<"null">>;
encode_canonical_value(true, _Enc) ->
    <<"true">>;
encode_canonical_value(false, _Enc) ->
    <<"false">>;
encode_canonical_value(I, _Enc) when is_integer(I) ->
    json:encode_integer(I);
encode_canonical_value(F, _Enc) when is_float(F), F == 0.0 ->
    <<"0">>;
encode_canonical_value(F, _Enc) when is_float(F) ->
    json:encode_float(F);
encode_canonical_value(B, _Enc) when is_binary(B) ->
    json:encode_binary(B);
encode_canonical_value(L, Enc) when is_list(L) ->
    json:encode_list(L, Enc);
encode_canonical_value(M, Enc) when is_map(M) ->
    json:encode_map(M, Enc).
