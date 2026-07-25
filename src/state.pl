% Swords and Sandals - state permainan yang bisa berubah.
%
% Cuma file ini yang boleh assert atau retract state permainan. File lain
% mengubah state lewat setter di sini, jadi aturan "satu fakta hidup per
% predikat" cukup dijaga di satu tempat.
%
% Semua setter urutannya sama: validasi argumen, hitung nilai penggantinya,
% retract fakta lama, assert yang baru. Tidak ada yang diubah sebelum validasi
% lolos, jadi command yang ditolak meninggalkan state persis seperti semula.

:- dynamic(game_phase/1).
:- dynamic(player_identity/1).
:- dynamic(player_stats/6).
:- dynamic(player_resources/4).
:- dynamic(player_progress/6).
:- dynamic(player_equipment/2).
:- dynamic(player_inventory/1).
:- dynamic(battle_state/8).
:- dynamic(forced_enemy_action/1).
:- dynamic(forced_player_action/1).
:- dynamic(rng_mode/1).
:- dynamic(rng_sequence/1).

% --- Pembantu numerik bersama ------------------------------------------
% Ditaruh di sini, bukan di combat.pl, karena state.pl di-consult paling awal
% dan file sesudahnya (combat, shop, progression) sama-sama butuh. GNU Prolog
% tidak punya module, jadi cukup satu definisi supaya tidak ada warning
% redefinisi.

clamp(Value, Low, _High, Low) :-
    Value < Low,
    !.
clamp(Value, _Low, High, High) :-
    Value > High,
    !.
clamp(Value, _Low, _High, Value).

% Nilai maksimum HP dan energi dihitung dari Vitality dan Stamina.
maximum_hp(Vitality, MaximumHP) :-
    MaximumHP is 60 + Vitality * 10.

maximum_energy(Stamina, MaximumEnergy) :-
    MaximumEnergy is 20 + Stamina * 5.

integer_between(Value, Low, High) :-
    integer(Value),
    Value >= Low,
    Value =< High.

nonnegative_integer(Value) :-
    integer(Value),
    Value >= 0.

% --- Setter ------------------------------------------------------------

set_game_phase(Phase) :-
    atom(Phase),
    retractall(game_phase(_)),
    assertz(game_phase(Phase)).

set_player_identity(Name) :-
    atom(Name),
    Name \== '',
    retractall(player_identity(_)),
    assertz(player_identity(Name)).

set_player_stats(Strength, Accuracy, Defense, Vitality, Stamina, Charisma) :-
    integer_between(Strength, 1, 10),
    integer_between(Accuracy, 1, 10),
    integer_between(Defense, 1, 10),
    integer_between(Vitality, 1, 10),
    integer_between(Stamina, 1, 10),
    integer_between(Charisma, 1, 10),
    retractall(player_stats(_, _, _, _, _, _)),
    assertz(player_stats(Strength, Accuracy, Defense,
                         Vitality, Stamina, Charisma)).

set_player_resources(CurrentHP, MaximumHP, CurrentEnergy, MaximumEnergy) :-
    nonnegative_integer(CurrentHP),
    nonnegative_integer(MaximumHP),
    nonnegative_integer(CurrentEnergy),
    nonnegative_integer(MaximumEnergy),
    CurrentHP =< MaximumHP,
    CurrentEnergy =< MaximumEnergy,
    retractall(player_resources(_, _, _, _)),
    assertz(player_resources(CurrentHP, MaximumHP,
                             CurrentEnergy, MaximumEnergy)).

set_player_progress(Level, Experience, Gold, Points,
                    OpponentIndex, TotalRounds) :-
    integer_between(Level, 1, 4),
    nonnegative_integer(Experience),
    nonnegative_integer(Gold),
    nonnegative_integer(Points),
    integer_between(OpponentIndex, 1, 4),
    nonnegative_integer(TotalRounds),
    retractall(player_progress(_, _, _, _, _, _)),
    assertz(player_progress(Level, Experience, Gold, Points,
                            OpponentIndex, TotalRounds)).

set_player_equipment(WeaponID, ArmorID) :-
    weapon(WeaponID, _, _, _, _),
    armor(ArmorID, _, _, _),
    retractall(player_equipment(_, _)),
    assertz(player_equipment(WeaponID, ArmorID)).

set_player_inventory(Inventory) :-
    proper_inventory(Inventory),
    retractall(player_inventory(_)),
    assertz(player_inventory(Inventory)).

set_battle_state(OpponentID, CurrentHP, MaximumHP, CurrentEnergy,
                 MaximumEnergy, Distance, Round, PotionsUsed) :-
    opponent(OpponentID, _, _, _, _, _, _, _, _, _, _),
    nonnegative_integer(CurrentHP),
    nonnegative_integer(MaximumHP),
    CurrentHP =< MaximumHP,
    nonnegative_integer(CurrentEnergy),
    nonnegative_integer(MaximumEnergy),
    CurrentEnergy =< MaximumEnergy,
    integer_between(Distance, 1, 5),
    integer(Round),
    Round >= 1,
    integer_between(PotionsUsed, 0, 1),
    retractall(battle_state(_, _, _, _, _, _, _, _)),
    assertz(battle_state(OpponentID, CurrentHP, MaximumHP, CurrentEnergy,
                         MaximumEnergy, Distance, Round, PotionsUsed)).

clear_battle_state :-
    retractall(battle_state(_, _, _, _, _, _, _, _)).

set_forced_enemy_action(Action) :-
    action(Action, _, _, _, _),
    retractall(forced_enemy_action(_)),
    assertz(forced_enemy_action(Action)).

clear_forced_enemy_action :-
    retractall(forced_enemy_action(_)).

set_forced_player_action(Action) :-
    action(Action, _, _, _, _),
    retractall(forced_player_action(_)),
    assertz(forced_player_action(Action)).

clear_forced_player_action :-
    retractall(forced_player_action(_)).

set_rng_state(Mode, Sequence) :-
    rng_mode_name(Mode),
    proper_integer_list(Sequence),
    retractall(rng_mode(_)),
    retractall(rng_sequence(_)),
    assertz(rng_mode(Mode)),
    assertz(rng_sequence(Sequence)).

rng_mode_name(normal).
rng_mode_name(test).

% Konsep wajib: rekursi - telusuri list sampai habis supaya list setengah jadi
% seperti [1|_] ikut ditolak. nonvar/1 di sini wajib: tanpa itu ekor yang masih
% variabel akan langsung ter-unify dengan [] dan lolos validasi.
proper_integer_list(List) :-
    nonvar(List),
    proper_integer_list_items(List).

proper_integer_list_items([]).
proper_integer_list_items([Head|Tail]) :-
    integer(Head),
    nonvar(Tail),
    proper_integer_list_items(Tail).

% Konsep wajib: rekursi - periksa isi inventory satu per satu sambil
% menghitungnya sekalian, jadi cek kapasitas tidak perlu lintasan kedua.
proper_inventory(Inventory) :-
    nonvar(Inventory),
    proper_inventory_items(Inventory, 0, Count),
    Count =< 2.

proper_inventory_items([], Count, Count).
proper_inventory_items([healing_potion|Tail], Count0, Count) :-
    nonvar(Tail),
    Count1 is Count0 + 1,
    proper_inventory_items(Tail, Count1, Count).

% --- Reset -------------------------------------------------------------

% Aman dipanggil berulang: retractall tidak pernah gagal pada predikat kosong.
reset_game_state :-
    retractall(game_phase(_)),
    retractall(player_identity(_)),
    retractall(player_stats(_, _, _, _, _, _)),
    retractall(player_resources(_, _, _, _)),
    retractall(player_progress(_, _, _, _, _, _)),
    retractall(player_equipment(_, _)),
    retractall(player_inventory(_)),
    retractall(battle_state(_, _, _, _, _, _, _, _)),
    retractall(forced_enemy_action(_)),
    retractall(forced_player_action(_)),
    retractall(rng_mode(_)),
    retractall(rng_sequence(_)),
    assertz(game_phase(not_started)),
    assertz(rng_mode(normal)),
    assertz(rng_sequence([])).

% --- New game ----------------------------------------------------------

% Versi non-interaktif dari start/0: validasi dan state awalnya sama, hanya
% tanpa prompt. start/0 membaca input pemain lalu memanggil predikat ini.
initialize_new_game(Name, Strength, Accuracy, Defense,
                    Vitality, Stamina, Charisma) :-
    atom(Name),
    Name \== '',
    valid_starting_attribute(Strength),
    valid_starting_attribute(Accuracy),
    valid_starting_attribute(Defense),
    valid_starting_attribute(Vitality),
    valid_starting_attribute(Stamina),
    valid_starting_attribute(Charisma),
    Total is Strength + Accuracy + Defense + Vitality + Stamina + Charisma,
    Total =:= 14,
    maximum_hp(Vitality, MaximumHP),
    maximum_energy(Stamina, MaximumEnergy),
    % Validasi selesai, jadi perubahan state boleh dimulai.
    reset_game_state,
    set_player_identity(Name),
    set_player_stats(Strength, Accuracy, Defense,
                     Vitality, Stamina, Charisma),
    set_player_resources(MaximumHP, MaximumHP, MaximumEnergy, MaximumEnergy),
    set_player_progress(1, 0, 40, 0, 1, 0),
    set_player_equipment(rusty_sword, cloth_wrap),
    set_player_inventory([healing_potion]),
    set_game_phase(tournament_menu).

valid_starting_attribute(Value) :-
    integer_between(Value, 1, 5).

% --- Snapshots ---------------------------------------------------------

% Satu term ground berisi seluruh state yang bisa berubah. Dipakai untuk
% membandingkan kondisi sebelum dan sesudah sebuah operasi.
state_snapshot(
    ironbound_state(
        phase(Phase),
        identity(Identity),
        stats(Stats),
        resources(Resources),
        progress(Progress),
        equipment(Equipment),
        inventory(Inventory),
        battle(Battle),
        forced_enemy(ForcedEnemy),
        forced_player(ForcedPlayer),
        rng(Mode, Sequence))) :-
    snapshot_value(game_phase(Phase0), Phase0, Phase),
    snapshot_value(player_identity(Identity0), Identity0, Identity),
    snapshot_value(player_stats(A, B, C, D, E, F),
                   stats(A, B, C, D, E, F), Stats),
    snapshot_value(player_resources(G, H, I, J),
                   resources(G, H, I, J), Resources),
    snapshot_value(player_progress(K, L, M, N, O, P),
                   progress(K, L, M, N, O, P), Progress),
    snapshot_value(player_equipment(Q, R), equipment(Q, R), Equipment),
    snapshot_value(player_inventory(S), S, Inventory),
    snapshot_value(battle_state(T, U, V, W, X, Y, Z, A1),
                   battle(T, U, V, W, X, Y, Z, A1), Battle),
    snapshot_value(forced_enemy_action(B1), B1, ForcedEnemy),
    snapshot_value(forced_player_action(C1), C1, ForcedPlayer),
    snapshot_value(rng_mode(D1), D1, Mode),
    snapshot_value(rng_sequence(E1), E1, Sequence).

% `none` dipakai supaya snapshot selalu ground dan bisa dibandingkan dengan ==.
snapshot_value(Fact, Shape, Value) :-
    (   call(Fact)
    ->  Value = Shape
    ;   Value = none
    ).

% Rollback yang dipakai persistence.pl kalau proses load gagal di tengah jalan.
% Bentuk snapshot-nya diperiksa dulu sebelum satu fakta pun disentuh.
restore_state_snapshot(Snapshot) :-
    Snapshot = ironbound_state(
        phase(Phase),
        identity(Identity),
        stats(Stats),
        resources(Resources),
        progress(Progress),
        equipment(Equipment),
        inventory(Inventory),
        battle(Battle),
        forced_enemy(ForcedEnemy),
        forced_player(ForcedPlayer),
        rng(Mode, Sequence)),
    atom(Phase),
    rng_mode_name(Mode),
    proper_integer_list(Sequence),
    reset_game_state,
    set_game_phase(Phase),
    set_rng_state(Mode, Sequence),
    restore_optional(Identity, set_player_identity(Identity)),
    restore_stats(Stats),
    restore_resources(Resources),
    restore_progress(Progress),
    restore_equipment(Equipment),
    restore_optional(Inventory, set_player_inventory(Inventory)),
    restore_battle(Battle),
    restore_optional(ForcedEnemy, set_forced_enemy_action(ForcedEnemy)),
    restore_optional(ForcedPlayer, set_forced_player_action(ForcedPlayer)).

restore_optional(none, _) :- !.
restore_optional(_, Goal) :-
    call(Goal).

restore_stats(none) :- !.
restore_stats(stats(A, B, C, D, E, F)) :-
    set_player_stats(A, B, C, D, E, F).

restore_resources(none) :- !.
restore_resources(resources(A, B, C, D)) :-
    set_player_resources(A, B, C, D).

restore_progress(none) :- !.
restore_progress(progress(A, B, C, D, E, F)) :-
    set_player_progress(A, B, C, D, E, F).

restore_equipment(none) :- !.
restore_equipment(equipment(Weapon, Armor)) :-
    set_player_equipment(Weapon, Armor).

restore_battle(none) :- !.
restore_battle(battle(A, B, C, D, E, F, G, H)) :-
    set_battle_state(A, B, C, D, E, F, G, H).

% --- Invariants --------------------------------------------------------

% Pemeriksaan invarian state, dipanggil di titik yang state-nya seharusnya
% sudah stabil.
state_valid :-
    singleton_fact(game_phase(_)),
    singleton_fact(rng_mode(_)),
    singleton_fact(rng_sequence(_)),
    game_phase(Phase),
    valid_phase_name(Phase),
    at_most_one_fact(forced_enemy_action(_)),
    at_most_one_fact(forced_player_action(_)),
    valid_player_state(Phase),
    valid_battle_presence(Phase).

valid_phase_name(not_started).
valid_phase_name(character_creation).
valid_phase_name(tournament_menu).
valid_phase_name(shop).
valid_phase_name(battle).
valid_phase_name(victory).
valid_phase_name(defeat).
valid_phase_name(terminated).

% Sebelum seorang gladiator ada, tidak ada yang perlu diperiksa.
valid_player_state(not_started) :-
    \+ player_identity(_),
    !.
valid_player_state(_) :-
    singleton_fact(player_identity(_)),
    singleton_fact(player_stats(_, _, _, _, _, _)),
    singleton_fact(player_resources(_, _, _, _)),
    singleton_fact(player_progress(_, _, _, _, _, _)),
    singleton_fact(player_equipment(_, _)),
    singleton_fact(player_inventory(_)),
    player_stats(Strength, Accuracy, Defense, Vitality, Stamina, Charisma),
    integer_between(Strength, 1, 10),
    integer_between(Accuracy, 1, 10),
    integer_between(Defense, 1, 10),
    integer_between(Vitality, 1, 10),
    integer_between(Stamina, 1, 10),
    integer_between(Charisma, 1, 10),
    player_resources(CurrentHP, MaximumHP, CurrentEnergy, MaximumEnergy),
    maximum_hp(Vitality, MaximumHP),
    maximum_energy(Stamina, MaximumEnergy),
    integer_between(CurrentHP, 0, MaximumHP),
    integer_between(CurrentEnergy, 0, MaximumEnergy),
    player_progress(Level, Experience, Gold, Points, OpponentIndex, Rounds),
    integer_between(Level, 1, 4),
    nonnegative_integer(Experience),
    nonnegative_integer(Gold),
    nonnegative_integer(Points),
    integer_between(OpponentIndex, 1, 4),
    nonnegative_integer(Rounds),
    player_equipment(WeaponID, ArmorID),
    weapon(WeaponID, _, _, _, _),
    armor(ArmorID, _, _, _),
    player_inventory(Inventory),
    proper_inventory(Inventory).

% State pertarungan harus ada saat battle dan tidak di tempat lain.
valid_battle_presence(battle) :-
    !,
    singleton_fact(battle_state(_, _, _, _, _, _, _, _)),
    battle_state(OpponentID, CurrentHP, MaximumHP, CurrentEnergy,
                 MaximumEnergy, Distance, Round, PotionsUsed),
    opponent(OpponentID, _, _, _, _, _, _, _, _, _, _),
    integer_between(CurrentHP, 0, MaximumHP),
    integer_between(CurrentEnergy, 0, MaximumEnergy),
    integer_between(Distance, 1, 5),
    integer(Round),
    Round >= 1,
    integer_between(PotionsUsed, 0, 1).
valid_battle_presence(_) :-
    \+ battle_state(_, _, _, _, _, _, _, _).

singleton_fact(Template) :-
    findall(x, Template, Matches),
    Matches == [x].

at_most_one_fact(Template) :-
    findall(x, Template, Matches),
    (   Matches == []
    ;   Matches == [x]
    ),
    !.
