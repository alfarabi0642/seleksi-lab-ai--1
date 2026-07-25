% Swords and Sandals - simpan dan muat.
%
% Konsep wajib: file processing - save file ditulis dan dibaca lewat stream
% eksplisit (open/4, write_term/3, read_term/3, close/1), bukan assert atau
% consult, jadi formatnya berupa skema yang jelas dan bisa divalidasi.
%
% Proses load bersifat transaksional: file dibaca dan divalidasi penuh dulu
% dengan validator yang sama seperti waktu menulis, baru state diganti. Save
% file yang rusak atau diedit manual tidak bisa membuat permainan ter-restore
% setengah jalan.

% --- Slot --------------------------------------------------------------

% Cuma ada tiga slot tetap. Path bebas tidak diterima, jadi slot yang salah
% ketik tidak bisa membuat game menulis ke luar folder saves/.
save_slot_file(slot1, 'saves/slot1.sav').
save_slot_file(slot2, 'saves/slot2.sav').
save_slot_file(slot3, 'saves/slot3.sav').

% --- Term save file -----------------------------------------------------

% build_save_term(Term) memetakan state sekarang ke skema v1. Fasenya selalu
% dinormalkan ke tournament_menu supaya save yang dibuat di toko terbuka lagi
% di aula, dan battle state tidak pernah ikut disimpan.
build_save_term(
        ironbound_save(
            v1,
            identity(Name),
            stats(Strength, Accuracy, Defense, Vitality, Stamina, Charisma),
            resources(CurrentHP, MaximumHP, CurrentEnergy, MaximumEnergy),
            progress(Level, Experience, Gold, Points,
                     OpponentIndex, TotalRounds),
            equipment(WeaponID, ArmorID),
            inventory(Inventory),
            phase(tournament_menu),
            random_seed(Seed))) :-
    player_identity(Name),
    player_stats(Strength, Accuracy, Defense, Vitality, Stamina, Charisma),
    player_resources(CurrentHP, MaximumHP, CurrentEnergy, MaximumEnergy),
    player_progress(Level, Experience, Gold, Points,
                    OpponentIndex, TotalRounds),
    player_equipment(WeaponID, ArmorID),
    player_inventory(Inventory),
    current_random_seed(Seed).

% Seed generator ikut disimpan supaya permainan yang di-load lanjut dengan
% urutan angka acak yang sama.
current_random_seed(Seed) :-
    catch(get_seed(Seed), _, fail),
    integer(Seed),
    !.
current_random_seed(0).

% --- Validasi skema ----------------------------------------------------

% Satu validator dipakai dua arah: sebuah term baru ditulis kalau term itu juga
% akan lolos waktu dibaca lagi.
valid_save_term(
        ironbound_save(
            v1,
            identity(Name),
            stats(Strength, Accuracy, Defense, Vitality, Stamina, Charisma),
            resources(CurrentHP, MaximumHP, CurrentEnergy, MaximumEnergy),
            progress(Level, Experience, Gold, Points,
                     OpponentIndex, TotalRounds),
            equipment(WeaponID, ArmorID),
            inventory(Inventory),
            phase(tournament_menu),
            random_seed(Seed))) :-
    atom(Name),
    Name \== '',
    integer_between(Strength, 1, 10),
    integer_between(Accuracy, 1, 10),
    integer_between(Defense, 1, 10),
    integer_between(Vitality, 1, 10),
    integer_between(Stamina, 1, 10),
    integer_between(Charisma, 1, 10),
    % Nilai maksimum harus cocok dengan atribut asalnya, jadi save yang diedit
    % manual untuk menaikkan HP tanpa menaikkan Vitality akan ketahuan.
    maximum_hp(Vitality, MaximumHP),
    maximum_energy(Stamina, MaximumEnergy),
    integer_between(CurrentHP, 0, MaximumHP),
    integer_between(CurrentEnergy, 0, MaximumEnergy),
    integer_between(Level, 1, 4),
    nonnegative_integer(Experience),
    nonnegative_integer(Gold),
    nonnegative_integer(Points),
    integer_between(OpponentIndex, 1, 4),
    nonnegative_integer(TotalRounds),
    weapon(WeaponID, _, _, _, _),
    armor(ArmorID, _, _, _),
    proper_inventory(Inventory),
    integer(Seed).

% --- Penulisan ---------------------------------------------------------

% save_game(Slot) dipanggil dari dalam loop perintah: tulis satu slot, pemain
% tetap di tempatnya.
save_game(Slot) :-
    game_phase(Phase),
    save_allowed_phase(Phase),
    save_slot_file(Slot, Path),
    build_save_term(Term),
    valid_save_term(Term),
    !,
    write_save_file(Path, Term),
    write('Game saved to '), write(Slot), write('.'), nl.
save_game(Slot) :-
    report_save_error(Slot).

save_allowed_phase(tournament_menu).
save_allowed_phase(shop).

% Konsep wajib: file processing - stream eksplisit, term di-quote, diakhiri
% titik, dan close/1 tetap dipanggil walaupun penulisannya error.
write_save_file(Path, Term) :-
    open(Path, write, Stream),
    catch(( write_term(Stream, Term, [quoted(true)]),
            write(Stream, '.'),
            nl(Stream),
            close(Stream)
          ),
          Error,
          ( catch(close(Stream), _, true),
            throw(Error)
          )).

% Konsep wajib: fail - cetak alasannya lalu gagal, tanpa menulis file apa pun.
report_save_error(_) :-
    game_phase(battle),
    !,
    write('Cannot save during battle. '),
    write('Finish the fight or load an earlier checkpoint.'), nl,
    fail.
report_save_error(Slot) :-
    \+ save_slot_file(Slot, _),
    !,
    write('Invalid save slot. Use slot1, slot2, or slot3.'), nl,
    fail.
report_save_error(_) :-
    \+ player_identity(_),
    !,
    write('There is no active game to save.'), nl,
    fail.
report_save_error(_) :-
    write('The current game state cannot be saved.'), nl,
    fail.

% --- Pemuatan ----------------------------------------------------------

% load_game_state(Slot) versi internal yang dipanggil loop perintah. Tidak
% memulai loop baru; load_game/1 di ui.pl yang mengurus bagian itu.
load_game_state(Slot) :-
    game_phase(Phase),
    load_allowed_phase(Phase),
    save_slot_file(Slot, Path),
    read_save_file(Path, Term),
    valid_save_term(Term),
    !,
    restore_save_term(Term),
    write('Game loaded from '), write(Slot), write('.'), nl.
load_game_state(Slot) :-
    report_load_error(Slot).

load_allowed_phase(not_started).
load_allowed_phase(tournament_menu).
load_allowed_phase(shop).
load_allowed_phase(victory).
load_allowed_phase(defeat).

% Konsep wajib: file processing - baca tepat satu term, lalu wajibkan
% end_of_file supaya file yang disisipi term kedua ikut ditolak. File hilang
% dan syntax error sama-sama gagal biasa, bukan memunculkan exception.
%
% Stream harus ditutup di semua jalur keluar, termasuk waktu pembacaannya cuma
% gagal tanpa error. Kalau tidak, handle-nya bocor dan Windows menolak
% menghapus file itu.
read_save_file(Path, Term) :-
    catch(open(Path, read, Stream), _, fail),
    (   catch(read_one_term(Stream, Candidate), _, fail)
    ->  Term = Candidate,
        ReadResult = ok
    ;   ReadResult = failed
    ),
    catch(close(Stream), _, true),
    ReadResult == ok.

read_one_term(Stream, Term) :-
    read_term(Stream, Term, []),
    Term \== end_of_file,
    read_term(Stream, Next, []),
    Next == end_of_file.

% State baru diganti setelah validasi lolos. Kalau penggantiannya tetap gagal,
% snapshot sebelum load dikembalikan supaya permainan pemain tidak hilang.
restore_save_term(Term) :-
    state_snapshot(Snapshot),
    (   apply_save_term(Term)
    ->  true
    ;   restore_state_snapshot(Snapshot),
        fail
    ).

apply_save_term(
        ironbound_save(
            v1,
            identity(Name),
            stats(Strength, Accuracy, Defense, Vitality, Stamina, Charisma),
            resources(CurrentHP, MaximumHP, CurrentEnergy, MaximumEnergy),
            progress(Level, Experience, Gold, Points,
                     OpponentIndex, TotalRounds),
            equipment(WeaponID, ArmorID),
            inventory(Inventory),
            phase(_),
            random_seed(Seed))) :-
    reset_game_state,
    set_player_identity(Name),
    set_player_stats(Strength, Accuracy, Defense,
                     Vitality, Stamina, Charisma),
    set_player_resources(CurrentHP, MaximumHP, CurrentEnergy, MaximumEnergy),
    set_player_progress(Level, Experience, Gold, Points,
                        OpponentIndex, TotalRounds),
    set_player_equipment(WeaponID, ArmorID),
    set_player_inventory(Inventory),
    restore_random_seed(Seed),
    set_game_phase(tournament_menu).

restore_random_seed(Seed) :-
    catch(set_seed(Seed), _, true).

report_load_error(_) :-
    game_phase(battle),
    !,
    write('Cannot load during battle.'), nl,
    fail.
report_load_error(Slot) :-
    \+ save_slot_file(Slot, _),
    !,
    write('Invalid save slot. Use slot1, slot2, or slot3.'), nl,
    fail.
report_load_error(Slot) :-
    save_slot_file(Slot, Path),
    \+ read_save_file(Path, _),
    !,
    write('No valid save exists in '), write(Slot), write('.'), nl,
    fail.
report_load_error(Slot) :-
    write('Save '), write(Slot),
    write(' is invalid or incompatible with schema v1.'), nl,
    write('Current game state was not changed.'), nl,
    fail.
