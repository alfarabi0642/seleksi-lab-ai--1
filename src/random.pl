% Swords and Sandals - adaptor bilangan acak.
%
% Tidak ada yang memanggil random/3 langsung, semuanya lewat roll_int/3.
% Ada dua mode: mode normal memakai generator GNU Prolog, mode deterministik
% memutar ulang urutan angka yang sudah ditentukan supaya jalannya permainan
% bisa diulang persis sama.

% Pindah ke mode deterministik dengan daftar roll yang sudah ditentukan.
set_test_rolls(List) :-
    proper_integer_list(List),
    set_rng_state(test, List).

set_normal_random :-
    set_rng_state(normal, []).

% roll_int(BawahInklusif, AtasInklusif, Nilai).
% Game memakai rentang inklusif; random/3 GNU Prolog memakai batas atas
% eksklusif, jadi penerjemahannya dilakukan di sini satu kali.
%
% Konsep wajib: cut - tiap mode langsung dikunci begitu cocok, supaya roll
% mode normal tidak jatuh ke klausa mode deterministik.
roll_int(Low, High, Value) :-
    rng_mode(normal),
    !,
    UpperExclusive is High + 1,
    random(Low, UpperExclusive, Value).
roll_int(Low, High, Value) :-
    rng_mode(test),
    rng_sequence([Next|Rest]),
    integer(Next),
    Next >= Low,
    Next =< High,
    !,
    set_rng_state(test, Rest),
    Value = Next.
% Sampai sini berarti urutannya habis atau angka berikutnya di luar rentang
% yang diminta. Laporkan lalu gagal daripada diam-diam memakai angka lain.
roll_int(Low, High, _) :-
    write('Test RNG error: expected a roll from '),
    write(Low), write(' through '), write(High), write('.'), nl,
    fail.
