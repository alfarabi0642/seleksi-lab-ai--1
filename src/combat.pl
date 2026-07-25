% Swords and Sandals - aturan combat.
%
% Isi file ini: rumus combat, guard aksi, eksekusi aksi, dan alur giliran
% pemain lalu musuh. Yang dicetak dari sini cuma pesan error dari guard.
% Sisanya dikembalikan sebagai data dan ui.pl yang menampilkannya.

% --- Rumus -------------------------------------------------------------

% hit_chance(PeluangDasarAksi, AkurasiPenyerang, DefensePembela, Peluang).
% Bobot accuracy sengaja lebih besar dari defense supaya build akurat masih
% sanggup menembus lawan berarmor.
hit_chance(Base, Accuracy, Defense, Chance) :-
    Raw is Base + Accuracy * 4 - Defense * 3,
    clamp(Raw, 15, 95, Chance).

% taunt_chance(AttackerCharisma, DefenderCharisma, Chance).
taunt_chance(AttackerCharisma, DefenderCharisma, Chance) :-
    Raw is 35 + AttackerCharisma * 8 - DefenderCharisma * 4,
    clamp(Raw, 15, 90, Chance).

% Roll 1..100 mendarat bila nilainya di bawah atau sama dengan peluang akhir.
roll_succeeds(Chance) :-
    roll_int(1, 100, Roll),
    Roll =< Chance.

% calculate_damage(StrengthPenyerang, WeaponID, ArmorPembelaID, Aksi,
%                  Ronde, Damage).
% Baru dipanggil setelah serangan dipastikan kena, supaya roll senjata tidak
% terpakai percuma waktu meleset. Semua langkahnya integer: pecahan aksi,
% bonus Sudden Death, armor, lalu dibatasi minimal 1.
calculate_damage(Strength, WeaponID, ArmorID, Action, Round, Damage) :-
    weapon(WeaponID, MinimumDamage, MaximumDamage, _, _),
    roll_int(MinimumDamage, MaximumDamage, WeaponRoll),
    BaseDamage is WeaponRoll + Strength * 2,
    action(Action, _, _, Numerator, Denominator),
    AfterAction is BaseDamage * Numerator // Denominator,
    sudden_death_multiplier(Round, SuddenNumerator, SuddenDenominator),
    AfterSudden is AfterAction * SuddenNumerator // SuddenDenominator,
    armor(ArmorID, Reduction, _, _),
    AfterArmor is AfterSudden - Reduction,
    clamp(AfterArmor, 1, AfterSudden, Damage).

% Sudden Death mulai di ronde kesepuluh.
sudden_death_multiplier(Round, 5, 4) :-
    Round >= 10,
    !.
sudden_death_multiplier(_, 1, 1).

% Benar selama pertarungan aktif berada dalam Sudden Death.
sudden_death :-
    battle_state(_, _, _, _, _, _, Round, _),
    Round >= 10.

% --- Persiapan pertarungan ---------------------------------------------

% begin_battle/0 membuka pertarungan berikutnya di tangga kekaisaran. Pemain
% dipulihkan penuh dulu, jadi tiap lawan dihadapi dengan kekuatan penuh.
begin_battle :-
    game_phase(tournament_menu),
    player_progress(_, _, _, _, OpponentIndex, _),
    opponent_order(OpponentIndex, OpponentID),
    opponent(OpponentID, _, _, _, _, Vitality, Stamina, _, _, _, _),
    maximum_hp(Vitality, OpponentMaximumHP),
    maximum_energy(Stamina, OpponentMaximumEnergy),
    player_stats(_, _, _, PlayerVitality, PlayerStamina, _),
    maximum_hp(PlayerVitality, PlayerMaximumHP),
    maximum_energy(PlayerStamina, PlayerMaximumEnergy),
    % Validasi selesai; perubahan state mulai di sini.
    set_player_resources(PlayerMaximumHP, PlayerMaximumHP,
                         PlayerMaximumEnergy, PlayerMaximumEnergy),
    clear_forced_enemy_action,
    clear_forced_player_action,
    set_battle_state(OpponentID, OpponentMaximumHP, OpponentMaximumHP,
                     OpponentMaximumEnergy, OpponentMaximumEnergy,
                     4, 1, 0),
    set_game_phase(battle).

% Tentukan lawan yang sedang berada di arena.
current_opponent(OpponentID) :-
    battle_state(OpponentID, _, _, _, _, _, _, _).

% --- Validasi aksi -----------------------------------------------------

melee_attack(quick_attack).
melee_attack(normal_attack).
melee_attack(power_attack).

% valid_player_action/1 cuma membaca state, tidak pernah menulis. Command yang
% ditolak karena itu tidak meninggalkan perubahan setengah jadi.
valid_player_action(Action) :-
    game_phase(battle),
    action(Action, EnergyCost, _, _, _),
    player_resources(_, _, Energy, _),
    Energy >= EnergyCost,
    player_action_distance_ok(Action),
    player_action_potion_ok(Action).

player_action_distance_ok(Action) :-
    melee_attack(Action),
    !,
    battle_state(_, _, _, _, _, 1, _, _).
player_action_distance_ok(charge) :-
    !,
    battle_state(_, _, _, _, _, Distance, _, _),
    Distance > 1.
player_action_distance_ok(_).

player_action_potion_ok(use(healing_potion)) :-
    !,
    player_inventory(Inventory),
    memberchk(healing_potion, Inventory),
    battle_state(_, _, _, _, _, _, _, 0),
    \+ sudden_death.
player_action_potion_ok(_).

% Konsep wajib: fail - tiap guard mencetak satu alasan lalu gagal. Loop
% perintah tinggal meminta input lagi, state tidak berubah.
report_player_action_error(_Action) :-
    \+ game_phase(battle),
    !,
    write('Command unavailable in the current phase.'), nl,
    fail.
report_player_action_error(Action) :-
    \+ action(Action, _, _, _, _),
    !,
    write('Unknown command for the current phase. Type help.'), nl,
    fail.
report_player_action_error(Action) :-
    melee_attack(Action),
    battle_state(_, _, _, _, _, Distance, _, _),
    Distance > 1,
    !,
    write('Too far for a melee attack. Current distance: '),
    write(Distance), write('.'), nl,
    write('Use charge to close the distance.'), nl,
    fail.
report_player_action_error(charge) :-
    battle_state(_, _, _, _, _, 1, _, _),
    !,
    write('Already in melee range. Charge is unavailable.'), nl,
    fail.
report_player_action_error(Action) :-
    action(Action, EnergyCost, _, _, _),
    player_resources(_, _, Energy, _),
    Energy < EnergyCost,
    !,
    write('Insufficient energy: '), write(Action),
    write(' requires '), write(EnergyCost), write(' EN.'), nl,
    write('You have '), write(Energy), write(' EN. Try rest.'), nl,
    fail.
report_player_action_error(use(healing_potion)) :-
    sudden_death,
    !,
    write('Healing potions cannot be used during Sudden Death.'), nl,
    fail.
report_player_action_error(use(healing_potion)) :-
    battle_state(_, _, _, _, _, _, _, PotionsUsed),
    PotionsUsed >= 1,
    !,
    write('A healing potion has already been used in this fight.'), nl,
    fail.
report_player_action_error(use(healing_potion)) :-
    !,
    write('You have no healing potion.'), nl,
    fail.
report_player_action_error(_) :-
    write('That action is not available right now.'), nl,
    fail.

% --- Player action execution -------------------------------------------

% execute_player_action(Action, Outcome) menjalankan satu aksi pemain saja.
% Giliran musuh, hitungan ronde, dan hadiah ditangani play_battle_action/1.
%
% Konsep wajib: cut - setelah aksi lolos validasi, cut mengunci pilihannya.
% Tanpa itu, kegagalan di tengah eksekusi bisa jatuh ke klausa pelapor error
% dan mencetak pesan kedua yang salah.
execute_player_action(Action, Outcome) :-
    valid_player_action(Action),
    !,
    apply_player_action(Action, Outcome).
execute_player_action(Action, _) :-
    report_player_action_error(Action).

apply_player_action(Action, Outcome) :-
    melee_attack(Action),
    !,
    spend_player_energy(Action),
    player_stats(Strength, Accuracy, _, _, _, _),
    player_equipment(WeaponID, _),
    battle_state(OpponentID, _, _, _, _, _, Round, _),
    opponent(OpponentID, _, _, _, Defense, _, _, _, _, OpponentArmor, _),
    action(Action, _, BaseChance, _, _),
    hit_chance(BaseChance, Accuracy, Defense, Chance),
    (   roll_succeeds(Chance)
    ->  calculate_damage(Strength, WeaponID, OpponentArmor,
                         Action, Round, Damage),
        damage_opponent(Damage, RemainingHP),
        Outcome = hit(Damage, RemainingHP)
    ;   Outcome = miss
    ).
apply_player_action(charge, Outcome) :-
    !,
    battle_state(_, _, _, _, _, Distance, _, _),
    NewDistance is max(1, Distance - 2),
    spend_player_energy(charge),
    move_battle_distance(NewDistance),
    (   NewDistance =:= 1
    ->  player_charge_impact(Outcome)
    ;   Outcome = moved(Distance, NewDistance)
    ).
apply_player_action(taunt, Outcome) :-
    !,
    spend_player_energy(taunt),
    player_stats(_, _, _, _, _, Charisma),
    battle_state(OpponentID, _, _, _, _, Distance, _, _),
    opponent(OpponentID, _, _, _, _, _, _, OpponentCharisma, _, _, _),
    taunt_chance(Charisma, OpponentCharisma, Chance),
    (   roll_succeeds(Chance)
    ->  forced_action_for_distance(Distance, ForcedAction),
        set_forced_enemy_action(ForcedAction),
        Outcome = taunt_success(ForcedAction)
    ;   Outcome = taunt_failed
    ).
apply_player_action(rest, rested(Restored, NewEnergy)) :-
    !,
    player_stats(_, _, _, _, Stamina, _),
    player_resources(HP, MaximumHP, Energy, MaximumEnergy),
    Recovery is 8 + Stamina * 2,
    Raw is Energy + Recovery,
    clamp(Raw, 0, MaximumEnergy, NewEnergy),
    Restored is NewEnergy - Energy,
    set_player_resources(HP, MaximumHP, NewEnergy, MaximumEnergy).
apply_player_action(use(healing_potion), healed(Healed, NewHP)) :-
    !,
    player_inventory(Inventory),
    remove_one_item(healing_potion, Inventory, Remaining),
    player_resources(HP, MaximumHP, Energy, MaximumEnergy),
    consumable(healing_potion, HealAmount, _, _),
    Raw is HP + HealAmount,
    clamp(Raw, 0, MaximumHP, NewHP),
    Healed is NewHP - HP,
    battle_state(OpponentID, OpponentHP, OpponentMaxHP, OpponentEnergy,
                 OpponentMaxEnergy, Distance, Round, _),
    set_player_inventory(Remaining),
    set_player_resources(NewHP, MaximumHP, Energy, MaximumEnergy),
    set_battle_state(OpponentID, OpponentHP, OpponentMaxHP, OpponentEnergy,
                     OpponentMaxEnergy, Distance, Round, 1).

% Taunt memaksa lawan menutup jarak, atau menyerang lebar saat melee.
forced_action_for_distance(Distance, charge) :-
    Distance > 1,
    !.
forced_action_for_distance(_, power_attack).

player_charge_impact(Outcome) :-
    player_stats(Strength, Accuracy, _, _, _, _),
    player_equipment(WeaponID, _),
    battle_state(OpponentID, _, _, _, _, _, Round, _),
    opponent(OpponentID, _, _, _, Defense, _, _, _, _, OpponentArmor, _),
    action(charge, _, BaseChance, _, _),
    hit_chance(BaseChance, Accuracy, Defense, Chance),
    (   roll_succeeds(Chance)
    ->  calculate_damage(Strength, WeaponID, OpponentArmor,
                         charge, Round, Damage),
        damage_opponent(Damage, RemainingHP),
        Outcome = charge_hit(Damage, RemainingHP)
    ;   Outcome = charge_miss
    ).

spend_player_energy(Action) :-
    action(Action, EnergyCost, _, _, _),
    player_resources(HP, MaximumHP, Energy, MaximumEnergy),
    NewEnergy is Energy - EnergyCost,
    set_player_resources(HP, MaximumHP, NewEnergy, MaximumEnergy).

% HP lawan tak pernah di bawah nol, jadi pemeriksaan kemenangan cukup =:= 0.
damage_opponent(Damage, RemainingHP) :-
    battle_state(OpponentID, OpponentHP, OpponentMaxHP, OpponentEnergy,
                 OpponentMaxEnergy, Distance, Round, PotionsUsed),
    Raw is OpponentHP - Damage,
    clamp(Raw, 0, OpponentMaxHP, RemainingHP),
    set_battle_state(OpponentID, RemainingHP, OpponentMaxHP, OpponentEnergy,
                     OpponentMaxEnergy, Distance, Round, PotionsUsed).

move_battle_distance(NewDistance) :-
    battle_state(OpponentID, OpponentHP, OpponentMaxHP, OpponentEnergy,
                 OpponentMaxEnergy, _, Round, PotionsUsed),
    set_battle_state(OpponentID, OpponentHP, OpponentMaxHP, OpponentEnergy,
                     OpponentMaxEnergy, NewDistance, Round, PotionsUsed).

% Konsep wajib: rekursi - hapus satu elemen yang cocok, urutan sisanya tetap.
% Cut-nya menahan backtracking supaya duplikat berikutnya tidak ikut hilang.
remove_one_item(Item, [Item|Tail], Tail) :-
    !.
remove_one_item(Item, [Head|Tail], [Head|Rest]) :-
    remove_one_item(Item, Tail, Rest).

% --- Eksekusi aksi musuh -----------------------------------------------

% valid_enemy_action/1 didefinisikan di enemy_ai.pl: AI memakainya untuk
% menyaring kandidat, di sini dipakai sebagai guard eksekusi. Karena AI sudah
% menyaring, penolakan di sini gagal diam-diam tanpa mencetak apa pun.
execute_enemy_action(Action, Outcome) :-
    valid_enemy_action(Action),
    !,
    apply_enemy_action(Action, Outcome).

apply_enemy_action(Action, Outcome) :-
    melee_attack(Action),
    !,
    spend_enemy_energy(Action),
    battle_state(OpponentID, _, _, _, _, _, Round, _),
    opponent(OpponentID, _, Strength, Accuracy, _, _, _, _,
             WeaponID, _, _),
    player_stats(_, _, Defense, _, _, _),
    player_equipment(_, PlayerArmor),
    action(Action, _, BaseChance, _, _),
    hit_chance(BaseChance, Accuracy, Defense, Chance),
    (   roll_succeeds(Chance)
    ->  calculate_damage(Strength, WeaponID, PlayerArmor,
                         Action, Round, Damage),
        damage_player(Damage, RemainingHP),
        Outcome = hit(Damage, RemainingHP)
    ;   Outcome = miss
    ).
apply_enemy_action(charge, Outcome) :-
    !,
    battle_state(_, _, _, _, _, Distance, _, _),
    NewDistance is max(1, Distance - 2),
    spend_enemy_energy(charge),
    move_battle_distance(NewDistance),
    (   NewDistance =:= 1
    ->  enemy_charge_impact(Outcome)
    ;   Outcome = moved(Distance, NewDistance)
    ).
apply_enemy_action(taunt, Outcome) :-
    !,
    spend_enemy_energy(taunt),
    battle_state(OpponentID, _, _, _, _, Distance, _, _),
    opponent(OpponentID, _, _, _, _, _, _, OpponentCharisma, _, _, _),
    player_stats(_, _, _, _, _, Charisma),
    taunt_chance(OpponentCharisma, Charisma, Chance),
    (   roll_succeeds(Chance)
    ->  forced_action_for_distance(Distance, ForcedAction),
        set_forced_player_action(ForcedAction),
        Outcome = taunt_success(ForcedAction)
    ;   Outcome = taunt_failed
    ).
apply_enemy_action(rest, rested(Restored, NewEnergy)) :-
    !,
    battle_state(OpponentID, OpponentHP, OpponentMaxHP, Energy,
                 MaximumEnergy, Distance, Round, PotionsUsed),
    opponent(OpponentID, _, _, _, _, _, Stamina, _, _, _, _),
    Recovery is 8 + Stamina * 2,
    Raw is Energy + Recovery,
    clamp(Raw, 0, MaximumEnergy, NewEnergy),
    Restored is NewEnergy - Energy,
    set_battle_state(OpponentID, OpponentHP, OpponentMaxHP, NewEnergy,
                     MaximumEnergy, Distance, Round, PotionsUsed).

enemy_charge_impact(Outcome) :-
    battle_state(OpponentID, _, _, _, _, _, Round, _),
    opponent(OpponentID, _, Strength, Accuracy, _, _, _, _, WeaponID, _, _),
    player_stats(_, _, Defense, _, _, _),
    player_equipment(_, PlayerArmor),
    action(charge, _, BaseChance, _, _),
    hit_chance(BaseChance, Accuracy, Defense, Chance),
    (   roll_succeeds(Chance)
    ->  calculate_damage(Strength, WeaponID, PlayerArmor,
                         charge, Round, Damage),
        damage_player(Damage, RemainingHP),
        Outcome = charge_hit(Damage, RemainingHP)
    ;   Outcome = charge_miss
    ).

spend_enemy_energy(Action) :-
    action(Action, EnergyCost, _, _, _),
    battle_state(OpponentID, OpponentHP, OpponentMaxHP, Energy,
                 MaximumEnergy, Distance, Round, PotionsUsed),
    NewEnergy is Energy - EnergyCost,
    set_battle_state(OpponentID, OpponentHP, OpponentMaxHP, NewEnergy,
                     MaximumEnergy, Distance, Round, PotionsUsed).

damage_player(Damage, RemainingHP) :-
    player_resources(HP, MaximumHP, Energy, MaximumEnergy),
    Raw is HP - Damage,
    clamp(Raw, 0, MaximumHP, RemainingHP),
    set_player_resources(RemainingHP, MaximumHP, Energy, MaximumEnergy).

% --- Alur giliran ------------------------------------------------------
%
% battle_turn/2 menjalankan satu ronde penuh: mengubah state, lalu
% mengembalikan list event yang menjelaskan apa yang terjadi. Tidak ada
% cetakan di sini. ui.pl yang merender event-nya, dan play_battle_action/1
% di bawah menggabungkan keduanya.

% Urutan satu ronde: pemain beraksi, counter ronde naik, kalau lawan mati
% pertarungan langsung diselesaikan sebelum ia sempat membalas. Kalau belum,
% musuh mendapat tepat satu aksi.
%
% Nama lawan disimpan dulu sebelum giliran jalan. Pukulan mematikan menghapus
% battle state, jadi tanpa salinan ini UI kehabisan nama untuk baris terakhir.
battle_turn(RequestedAction, Events) :-
    game_phase(battle),
    current_opponent(OpponentID),
    opponent(OpponentID, OpponentName, _, _, _, _, _, _, _, _, _),
    varro_enraged_now(EnragedBefore),
    execute_player_action(RequestedAction, PlayerOutcome),
    increment_total_rounds,
    enrage_events(EnragedBefore, EnrageEvents),
    battle_continuation_events(ContinuationEvents),
    append([opponent_context(OpponentName),
            player_action(RequestedAction, PlayerOutcome)|EnrageEvents],
           ContinuationEvents, Events).

% Taunt musuh yang berhasil mengambil alih giliran pemain. Aksi paksanya
% jalan otomatis, atau jadi rest kalau energinya tidak cukup.
resolve_forced_player_turn(Events) :-
    game_phase(battle),
    forced_player_action(Forced),
    clear_forced_player_action,
    (   valid_player_action(Forced)
    ->  ForcedEvents = [forced_player(Forced)],
        Action = Forced
    ;   ForcedEvents = [forced_player_unaffordable(Forced)],
        Action = rest
    ),
    battle_turn(Action, TurnEvents),
    append(ForcedEvents, TurnEvents, Events).

battle_continuation_events(Events) :-
    opponent_defeated,
    !,
    current_opponent(OpponentID),
    player_progress(LevelBefore, _, GoldBefore, _, _, _),
    resolve_battle_victory,
    player_progress(LevelAfter, _, GoldAfter, PointsAfter, _, _),
    GoldGained is GoldAfter - GoldBefore,
    opponent_reward(OpponentID, _, ExperienceGained),
    game_phase(Phase),
    victory_level_events(LevelBefore, LevelAfter, PointsAfter, LevelEvents),
    append([opponent_defeated(OpponentID),
            reward(GoldGained, ExperienceGained)],
           LevelEvents, RewardEvents),
    append(RewardEvents, [battle_finished(Phase)], Events).
battle_continuation_events(Events) :-
    execute_enemy_turn(EnemyEvents),
    (   player_defeated
    ->  current_opponent(OpponentID),
        resolve_battle_defeat,
        append(EnemyEvents, [player_defeated, battle_finished(defeat),
                             defeated_by(OpponentID)], Events)
    ;   advance_battle_round,
        battle_state(_, _, _, _, _, _, Round, _),
        append(EnemyEvents, [round_advanced(Round)], Events)
    ).

victory_level_events(Level, Level, _, []) :-
    !.
victory_level_events(_, LevelAfter, Points, [level_up(LevelAfter, Points)]).

% Tepat satu aksi musuh per ronde. AI memilihnya; combat.pl menjalankannya.
execute_enemy_turn(Events) :-
    choose_enemy_action(Action),
    (   execute_enemy_action(Action, Outcome)
    ->  Events = [enemy_action(Action, Outcome)]
    ;   Events = [enemy_action(rest, skipped)]
    ).

% Pergantian fase Emperor Varro diumumkan sekali saja: hanya kalau HP-nya
% masih di atas ambang sebelum pukulan dan sudah di bawah atau tepat di
% ambang sesudahnya.
varro_enraged_now(Enraged) :-
    (   battle_state(varro, CurrentHP, MaximumHP, _, _, _, _, _),
        CurrentHP * 100 =< MaximumHP * 35
    ->  Enraged = yes
    ;   Enraged = no
    ).

enrage_events(no, [enemy_enraged(varro)]) :-
    varro_enraged_now(yes),
    !.
enrage_events(_, []).

opponent_defeated :-
    battle_state(_, 0, _, _, _, _, _, _).

player_defeated :-
    player_resources(0, _, _, _).

% Semua aksi pemain yang sah dihitung ke total ronde, termasuk yang menutup
% pertarungan. Command informasi dan command yang ditolak tidak sampai sini.
increment_total_rounds :-
    player_progress(Level, Experience, Gold, Points, OpponentIndex, Rounds),
    NewRounds is Rounds + 1,
    set_player_progress(Level, Experience, Gold, Points,
                        OpponentIndex, NewRounds).

advance_battle_round :-
    battle_state(OpponentID, OpponentHP, OpponentMaxHP, OpponentEnergy,
                 OpponentMaxEnergy, Distance, Round, PotionsUsed),
    NewRound is Round + 1,
    set_battle_state(OpponentID, OpponentHP, OpponentMaxHP, OpponentEnergy,
                     OpponentMaxEnergy, Distance, NewRound, PotionsUsed).

% play_battle_action/1 dipanggil loop perintah: jalankan giliran, lalu serahkan
% event-nya ke ui.pl.
play_battle_action(Action) :-
    battle_turn(Action, Events),
    print_battle_events(Events).
