% Swords and Sandals - entry point program.
%
% Game gladiator berbasis giliran untuk GNU Prolog 1.5.0 natif.
% Penulis: Al Farabi (13524086).
%
% Jalankan dari root repository:
%
%     gprolog --consult-file src/main.pl
%     | ?- start.
%
% GNU Prolog tidak punya module, jadi semua file berbagi satu namespace dan
% tiap nama predikat publik dibuat unik di seluruh program. ensure_loaded/1
% tidak dipakai karena GNU Prolog memang tidak menyediakannya.

:- initialization(load_game_sources).

% Urutan consult tidak boleh diubah: data.pl dan state.pl mendefinisikan fakta
% yang dipakai file di bawahnya, dan ui.pl memakai semuanya.
game_sources(['data.pl', 'state.pl', 'random.pl', 'combat.pl', 'enemy_ai.pl',
              'progression.pl', 'shop.pl', 'persistence.pl', 'ui.pl']).

% consult/1 mencari file relatif terhadap direktori kerja, bukan terhadap
% main.pl. Prefix-nya dicari sekali supaya program tetap jalan baik dari root
% repository maupun dari dalam src/.
source_prefix('src/') :-
    file_exists('src/data.pl'),
    !.
source_prefix('') :-
    file_exists('data.pl').

% Konsep wajib: rekursi - consult file sumber satu per satu sesuai urutan tadi.
consult_sources(_, []).
consult_sources(Prefix, [File|Rest]) :-
    atom_concat(Prefix, File, Path),
    consult(Path),
    consult_sources(Prefix, Rest).

% reset_game_state/0 menyetel fase ke not_started dan mode acak ke normal,
% supaya start/0 dan load_game/1 sama-sama mulai dari kondisi yang jelas.
% Ini baru dijalankan kalau seluruh file sumber berhasil dimuat.
load_game_sources :-
    source_prefix(Prefix),
    !,
    game_sources(Files),
    consult_sources(Prefix, Files),
    reset_game_state.
load_game_sources :-
    write('ERROR: the Swords and Sandals source files were not found.'), nl,
    write('Run gprolog from the repository root:'), nl,
    write('    gprolog --consult-file src/main.pl'), nl.
