% Swords and Sandals - sistem keputusan musuh.
%
% Tidak ada lawan yang urutan gilirannya di-hardcode. Keputusannya datang dari
% aturan prioritas yang sama untuk semua lawan, ditambah tabel bobot
% kepribadian. Brakka jadi nekat dan Cassia jadi sabar lewat kode yang sama,
% cuma beda angka bobotnya.

% --- Kelayakan ---------------------------------------------------------

% valid_enemy_action(Action) satu-satunya tempat yang mendefinisikan "lawan
% boleh melakukan ini sekarang". AI memakainya untuk menyaring kandidat dan
% combat.pl memakainya sebagai guard eksekusi, jadi keduanya tidak bisa beda.
valid_enemy_action(Action) :-
    game_phase(battle),
    action(Action, EnergyCost, _, _, _),
    Action \== use(healing_potion),
    battle_state(_, _, _, Energy, _, Distance, _, _),
    Energy >= EnergyCost,
    enemy_action_distance_ok(Action, Distance).

enemy_action_distance_ok(Action, Distance) :-
    melee_attack(Action),
    !,
    Distance =:= 1.
enemy_action_distance_ok(charge, Distance) :-
    !,
    Distance > 1.
enemy_action_distance_ok(_, _).

% --- Aturan prioritas berurutan ----------------------------------------

% Konsep wajib: cut - aturan pertama yang cocok langsung dikunci. Tanpa cut,
% satu keputusan bisa menghasilkan beberapa jawaban dan lawan kelihatan beraksi
% dua kali dalam satu giliran.
%
% Urutan prioritasnya:
%   1. patuhi taunt yang memaksa aksi sah dan terjangkau;
%   2. rest bila aksi paksa tidak terjangkau;
%   3. rest bila energi hampir habis;
%   4. tutup jarak, atau rest bila charge tak terjangkau;
%   5. ambil power attack yang bisa mengakhiri pertarungan sekarang;
%   6. selain itu pilih aksi berbobot dari kepribadian aktif.
choose_enemy_action(Action) :-
    forced_enemy_choice(Action),
    !.
choose_enemy_action(rest) :-
    battle_state(_, _, _, Energy, _, _, _, _),
    Energy < 3,
    !.
choose_enemy_action(Action) :-
    battle_state(_, _, _, Energy, _, Distance, _, _),
    Distance > 1,
    (   Energy >= 6
    ->  Action = charge
    ;   Action = rest
    ),
    !.
choose_enemy_action(power_attack) :-
    enemy_can_finish_with_power,
    !.
choose_enemy_action(Action) :-
    active_enemy_profile(Profile),
    weighted_enemy_action(Profile, Action),
    !.
% Pilihan terakhir kalau semua opsi berbobot habis tersaring: rest.
choose_enemy_action(rest).

% Aksi paksa selalu dihapus setelah dibaca, jalan atau tidak, supaya satu taunt
% tidak mengendalikan dua giliran musuh.
forced_enemy_choice(Action) :-
    forced_enemy_action(Forced),
    clear_forced_enemy_action,
    (   valid_enemy_action(Forced)
    ->  Action = Forced
    ;   Action = rest
    ).

% Cek apakah power attack dengan roll terbaiknya bisa menghabisi pemain giliran
% ini. Hitungannya memakai rumus damage yang sama dengan yang dipakai combat,
% termasuk Sudden Death dan armor pemain, jadi perkiraannya tidak meleset.
enemy_can_finish_with_power :-
    valid_enemy_action(power_attack),
    battle_state(OpponentID, _, _, _, _, _, Round, _),
    opponent(OpponentID, _, Strength, _, _, _, _, _, WeaponID, _, _),
    weapon(WeaponID, _, MaximumDamage, _, _),
    player_equipment(_, PlayerArmor),
    armor(PlayerArmor, Reduction, _, _),
    action(power_attack, _, _, Numerator, Denominator),
    BaseDamage is MaximumDamage + Strength * 2,
    AfterAction is BaseDamage * Numerator // Denominator,
    sudden_death_multiplier(Round, SuddenNumerator, SuddenDenominator),
    AfterSudden is AfterAction * SuddenNumerator // SuddenDenominator,
    AfterArmor is AfterSudden - Reduction,
    clamp(AfterArmor, 1, AfterSudden, MaximumEstimate),
    player_resources(CurrentHP, _, _, _),
    MaximumEstimate >= CurrentHP.

% --- Kepribadian -------------------------------------------------------

% Cuma Emperor Varro yang punya fase kedua. Perbandingannya integer semua, jadi
% ambang 35% itu persis: di 49/140 dia sudah enraged.
%
% Konsep wajib: cut - kunci profil enraged sebelum fakta profil dasar sempat
% terbaca.
active_enemy_profile(enraged) :-
    battle_state(varro, CurrentHP, MaximumHP, _, _, _, _, _),
    CurrentHP * 100 =< MaximumHP * 35,
    !.
active_enemy_profile(Profile) :-
    battle_state(OpponentID, _, _, _, _, _, _, _),
    opponent(OpponentID, _, _, _, _, _, _, _, _, _, Profile).

% --- Pemilihan berbobot ------------------------------------------------

% Buang aksi yang tidak bisa dilakukan, jumlahkan bobot sisanya, roll sekali di
% rentang itu, lalu telusuri sampai roll-nya jatuh di bagian salah satu aksi.
weighted_enemy_action(Profile, Action) :-
    profile_weights(Profile, Weights),
    filter_valid_weights(Weights, Available),
    Available \== [],
    sum_action_weights(Available, Total),
    Total > 0,
    roll_int(1, Total, Roll),
    pick_weighted_action(Available, Roll, Action).

% Konsep wajib: rekursi + list - sisakan hanya entri bobot yang aksinya sah dan
% energinya cukup.
filter_valid_weights([], []).
filter_valid_weights([Action-Weight|Tail], [Action-Weight|Rest]) :-
    valid_enemy_action(Action),
    !,
    filter_valid_weights(Tail, Rest).
filter_valid_weights([_|Tail], Rest) :-
    filter_valid_weights(Tail, Rest).

% Konsep wajib: rekursi - jumlahkan bobot yang tersisa supaya rentang roll pas
% dengan aksi yang lolos filter.
sum_action_weights([], 0).
sum_action_weights([_-Weight|Tail], Total) :-
    sum_action_weights(Tail, Rest),
    Total is Rest + Weight.

% Konsep wajib: rekursi - kurangi roll dengan bobot tiap aksi sampai nilainya
% jatuh di bagian aksi yang sedang diperiksa.
pick_weighted_action([Action-Weight|_], Roll, Action) :-
    Roll =< Weight,
    !.
pick_weighted_action([_-Weight|Tail], Roll, Action) :-
    Remaining is Roll - Weight,
    pick_weighted_action(Tail, Remaining, Action).
