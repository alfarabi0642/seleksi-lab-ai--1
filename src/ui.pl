% Swords and Sandals - interface terminal.
%
% Semua teks yang dilihat pemain dan loop perintah yang membaca input ada di
% file ini. Tidak ada hitungan combat, harga, atau progres di sini; file ini
% hanya menampilkan hasil yang dikembalikan lapisan aturan.

% --- Entry point -------------------------------------------------------

% start/0 membuat gladiator baru lalu masuk ke loop perintah.
start :-
    game_phase(Phase),
    startable_phase(Phase),
    !,
    reset_game_state,
    randomize,
    set_game_phase(character_creation),
    print_opening,
    (   create_character
    ->  print_character_summary,
        game_loop
    ;   set_game_phase(terminated)
    ).
start :-
    write('A game is already in progress. '),
    write('Use quit. to end it before starting a new one.'), nl,
    fail.

% Run baru bisa dimulai dari sesi baru atau setelah sesi yang sudah selesai.
startable_phase(not_started).
startable_phase(victory).
startable_phase(defeat).
startable_phase(terminated).

% load_game/1 versi top level: restore satu slot lalu masuk ke loop perintah.
% Di dalam loop, dispatcher memanggil load_game_state/1, jadi load tidak pernah
% membuat loop perintah bersarang.
load_game(Slot) :-
    load_game_state(Slot),
    print_status,
    game_loop.

% --- Pembuatan karakter ------------------------------------------------

print_opening :-
    nl,
    print_rule,
    write('                 Swords and Sandals'), nl,
    print_rule,
    nl,
    write('Vharos grants freedom to only one kind of prisoner:'), nl,
    write('a champion.'), nl,
    nl,
    write('Defeat the four names on the imperial ladder.'), nl,
    write('Fall once, and the arena keeps your name.'), nl,
    nl,
    write('Enter your gladiator name as a Prolog atom.'), nl,
    write('Example: marcus.'), nl,
    nl.

print_rule :-
    write('=================================================='), nl.

% Konsep wajib: rekursi - alokasi yang tidak sah membuat semua atribut diminta
% ulang dari awal, bukan menyisakan karakter setengah jadi.
create_character :-
    read_name(Name),
    create_attributes(Name).

create_attributes(Name) :-
    print_allocation_rules,
    read_attribute('Strength', Strength),
    read_attribute('Accuracy', Accuracy),
    read_attribute('Defense', Defense),
    read_attribute('Vitality', Vitality),
    read_attribute('Stamina', Stamina),
    read_attribute('Charisma', Charisma),
    (   initialize_new_game(Name, Strength, Accuracy, Defense,
                            Vitality, Stamina, Charisma)
    ->  true
    ;   print_allocation_error(Strength, Accuracy, Defense,
                              Vitality, Stamina, Charisma),
        create_attributes(Name)
    ).

print_allocation_rules :-
    nl,
    write('Allocate six attributes. Each value must be 1-5.'), nl,
    write('The total must equal 14.'), nl,
    nl.

print_allocation_error(Strength, Accuracy, Defense,
                       Vitality, Stamina, Charisma) :-
    Total is Strength + Accuracy + Defense + Vitality + Stamina + Charisma,
    nl,
    (   Total =\= 14
    ->  write('Invalid allocation: attribute total must equal 14.'), nl,
        write('Your total was '), write(Total), write('.'), nl
    ;   write('Invalid allocation: each attribute must be 1-5.'), nl
    ),
    write('No character state was created. '),
    write('Enter all six attributes again.'), nl.

% Prompt pembuatan karakter mengulang sampai input-nya sah, jadi keduanya harus
% memeriksa end_of_file lebih dulu. Tanpa itu, stdin yang habis akan terbaca
% end_of_file terus-menerus dan pengulangannya tidak pernah berhenti.
read_name(Name) :-
    write('Name: '),
    read(Input),
    (   Input == end_of_file
    ->  print_input_ended,
        fail
    ;   valid_name(Input)
    ->  Name = Input
    ;   write('The name must be a non-empty Prolog atom, such as marcus.'),
        nl,
        read_name(Name)
    ).

valid_name(Input) :-
    atom(Input),
    Input \== '',
    Input \== end_of_file.

read_attribute(Label, Value) :-
    write(Label), write(': '),
    read(Input),
    (   integer(Input)
    ->  Value = Input
    ;   Input == end_of_file
    ->  print_input_ended,
        fail
    ;   write('Enter an integer followed by a period, such as 3.'), nl,
        read_attribute(Label, Value)
    ).

print_input_ended :-
    nl,
    write('Input ended before the gladiator was created.'), nl.

print_character_summary :-
    player_identity(Name),
    player_resources(HP, MaximumHP, Energy, MaximumEnergy),
    player_progress(_, _, Gold, _, _, _),
    nl,
    write('The registrar seals your name into the tournament ledger.'), nl,
    nl,
    write('Gladiator created: '), write(Name), nl,
    write('HP: '), write(HP), write('/'), write(MaximumHP), nl,
    write('Energy: '), write(Energy), write('/'), write(MaximumEnergy), nl,
    nl,
    write('Starting equipment : rusty_sword, cloth_wrap'), nl,
    write('Starting inventory : 1 healing_potion'), nl,
    write('Starting gold      : '), write(Gold), nl,
    write('First opponent     : Tiber the Unscarred'), nl,
    nl,
    write('Type help. to see available commands.'), nl.

% --- Loop perintah -----------------------------------------------------

% Konsep wajib: loop - repeat/0 yang menjalankan seluruh sesi. Tiap iterasi
% membaca satu term lalu men-dispatch-nya. Loop berhenti waktu ada iterasi yang
% mengembalikan `stop`, dan cut di akhir menahan repeat supaya tidak backtrack
% masuk lagi.
game_loop :-
    repeat,
    loop_iteration(Control),
    Control == stop,
    !.

% Konsep wajib: cut - fase akhir dikunci supaya ringkasannya dicetak sekali
% saja, lalu keluar dari loop.
loop_iteration(stop) :-
    game_phase(victory),
    !,
    print_victory_summary.
loop_iteration(stop) :-
    game_phase(defeat),
    !,
    print_defeat_summary.
loop_iteration(stop) :-
    game_phase(terminated),
    !.
% Taunt musuh yang berhasil mengambil giliran pemain berikutnya, jadi harus
% diselesaikan dulu sebelum prompt ditampilkan.
loop_iteration(Control) :-
    game_phase(battle),
    forced_player_action(_),
    !,
    (   resolve_forced_player_turn(Events)
    ->  print_battle_events(Events)
    ;   true
    ),
    Control = continue.
loop_iteration(Control) :-
    nl,
    write('Command > '),
    read(Command),
    % Konsep wajib: fail - command yang ditolak sudah mencetak alasannya
    % sendiri, jadi loop tinggal lanjut, bukan mengakhiri permainan.
    (   dispatch_command(Command, Result)
    ->  Control = Result
    ;   Control = continue
    ).

% --- Dispatch per fase -------------------------------------------------

% dispatch_command(Command, LoopControl).
% Command dikelompokkan per fase. Yang tidak cocok dengan satu pun klausa yang
% diizinkan jatuh ke dua klausa penolakan di bawah, yang mencetak alasannya
% lalu gagal.
dispatch_command(quit, stop) :-
    !,
    print_quit_warning,
    set_game_phase(terminated).
dispatch_command(end_of_file, stop) :-
    !,
    set_game_phase(terminated).
dispatch_command(help, continue) :-
    !,
    print_help.

% Command informasi: tersedia di tiap fase aktif, tak pernah menghabiskan giliran.
dispatch_command(status, continue) :-
    active_game,
    !,
    print_status.
dispatch_command(inventory, continue) :-
    active_game,
    !,
    print_inventory.

% Menu turnamen.
dispatch_command(opponent, continue) :-
    game_phase(tournament_menu),
    !,
    print_opponent.
dispatch_command(train(Attribute), continue) :-
    game_phase(tournament_menu),
    !,
    train(Attribute).
dispatch_command(shop, continue) :-
    game_phase(tournament_menu),
    !,
    enter_shop,
    write('You enter the arena market.'), nl.
dispatch_command(fight, continue) :-
    game_phase(tournament_menu),
    !,
    print_unspent_points_warning,
    begin_battle,
    print_opponent_introduction,
    print_battle_status.

% Toko.
dispatch_command(catalog, continue) :-
    game_phase(shop),
    !,
    print_catalog.
dispatch_command(buy(Item), continue) :-
    game_phase(shop),
    !,
    buy(Item).
dispatch_command(leave_shop, continue) :-
    game_phase(shop),
    !,
    leave_shop,
    write('You return to the tournament hall.'), nl.

% Simpan dan muat adalah command dalam loop di luar battle.
dispatch_command(save_game(Slot), continue) :-
    outside_battle,
    !,
    save_game(Slot).
dispatch_command(load_game(Slot), continue) :-
    outside_battle,
    !,
    load_game_state(Slot).

% Battle.
% (aksi combat di-dispatch lewat klausa battle_command umum di bawah)
dispatch_command(battle_status, continue) :-
    game_phase(battle),
    !,
    print_battle_status.
dispatch_command(Command, continue) :-
    game_phase(battle),
    battle_command(Command),
    !,
    play_battle_action(Command).

% Penolakan. Command yang dikenal tapi salah fase mendapat pesan spesifik;
% selain itu dianggap tidak dikenal.
dispatch_command(Command, _) :-
    known_command(Command),
    !,
    print_wrong_phase(Command),
    fail.
dispatch_command(_, _) :-
    write('Unknown command for the current phase. Type help.'), nl,
    fail.

battle_command(quick_attack).
battle_command(normal_attack).
battle_command(power_attack).
battle_command(charge).
battle_command(taunt).
battle_command(rest).
battle_command(use(healing_potion)).

known_command(status).
known_command(inventory).
known_command(opponent).
known_command(train(_)).
known_command(shop).
known_command(fight).
known_command(catalog).
known_command(buy(_)).
known_command(leave_shop).
known_command(save_game(_)).
known_command(load_game(_)).
known_command(battle_status).
known_command(Command) :-
    battle_command(Command).

active_game :-
    game_phase(Phase),
    Phase \== not_started,
    Phase \== terminated.

outside_battle :-
    active_game,
    \+ game_phase(battle).

print_wrong_phase(Command) :-
    game_phase(battle),
    shop_command(Command),
    !,
    write('Command unavailable during a battle.'), nl.
print_wrong_phase(Command) :-
    shop_command(Command),
    !,
    write('Command unavailable in the current phase. Enter shop first.'), nl.
print_wrong_phase(Command) :-
    battle_command(Command),
    !,
    write('Command unavailable in the current phase. '),
    write('Use fight. to enter the arena.'), nl.
print_wrong_phase(battle_status) :-
    !,
    write('Command unavailable in the current phase. '),
    write('There is no active battle.'), nl.
print_wrong_phase(_) :-
    write('Command unavailable in the current phase. Type help.'), nl.

shop_command(catalog).
shop_command(buy(_)).
shop_command(leave_shop).

% --- Penampilan event pertarungan --------------------------------------

% Konsep wajib: rekursi + list - cetak event satu giliran secara berurutan.
% Nama lawan diambil dari list event, bukan dari state, karena pertarungan yang
% selesai di giliran ini sudah menghapus battle state-nya.
print_battle_events(Events) :-
    events_opponent_name(Events, OpponentName),
    print_event_list(Events, OpponentName).

events_opponent_name(Events, Name) :-
    memberchk(opponent_context(Name), Events),
    !.
events_opponent_name(_, Name) :-
    current_opponent_name(Name).

print_event_list([], _).
print_event_list([Event|Rest], OpponentName) :-
    print_battle_event(Event, OpponentName),
    print_event_list(Rest, OpponentName).

print_battle_event(opponent_context(_), _) :-
    !.
print_battle_event(Event, OpponentName) :-
    print_battle_event_text(Event, OpponentName).

print_battle_event_text(forced_player(Action), _) :-
    !,
    player_identity(Name),
    nl,
    write(Name), write(' is forced to use '), write(Action),
    write('.'), nl.
print_battle_event_text(forced_player_unaffordable(Action), _) :-
    !,
    player_identity(Name),
    nl,
    write(Name), write(' cannot afford the forced '), write(Action),
    write(' and rests instead.'), nl.
print_battle_event_text(player_action(Action, Outcome), OpponentName) :-
    !,
    player_identity(Name),
    print_action_outcome(Name, OpponentName, Action, Outcome).
print_battle_event_text(enemy_action(Action, Outcome), OpponentName) :-
    !,
    print_action_outcome(OpponentName, OpponentName, Action, Outcome).
print_battle_event_text(enemy_enraged(varro), _) :-
    !,
    nl,
    write('Varro tears the Iron Laurel from his armor.'), nl,
    nl,
    write('"No more ceremony."'), nl,
    nl,
    write('Emperor Varro is ENRAGED.'), nl.
print_battle_event_text(opponent_defeated(OpponentID), _) :-
    !,
    print_opponent_defeat_text(OpponentID).
print_battle_event_text(reward(Gold, Experience), _) :-
    !,
    nl,
    write('Gold gained : '), write(Gold), nl,
    write('XP gained   : '), write(Experience), nl.
print_battle_event_text(level_up(Level, Points), _) :-
    !,
    player_identity(Name),
    write('Level up! '), write(Name), write(' reached level '),
    write(Level), write('.'), nl,
    write('Unspent stat points: '), write(Points), nl.
print_battle_event_text(player_defeated, _) :-
    !,
    player_identity(Name),
    nl,
    write(Name), write(' has fallen.'), nl.
print_battle_event_text(defeated_by(_), _).
print_battle_event_text(battle_finished(tournament_menu), _) :-
    !,
    print_between_fights_summary.
print_battle_event_text(battle_finished(_), _).
print_battle_event_text(round_advanced(_), _) :-
    !,
    print_battle_status.

print_action_outcome(Name, OpponentName, Action, hit(Damage, RemainingHP)) :-
    !,
    write(Name), write(' hits with a '), write(Action),
    write(' for '), write(Damage), write(' damage.'), nl,
    print_target_hp(Name, OpponentName, RemainingHP).
print_action_outcome(Name, _OpponentName, Action, miss) :-
    !,
    write(Name), write(' misses the '), write(Action), write('.'), nl.
print_action_outcome(Name, _OpponentName, charge, moved(From, To)) :-
    !,
    write(Name), write(' charges from '), write(From),
    write(' meters to '), write(To), write(' meters.'), nl,
    write('No impact: the opponent remains out of melee range.'), nl.
print_action_outcome(Name, OpponentName, charge, charge_hit(Damage, RemainingHP)) :-
    !,
    write(Name), write(' charges into melee range and hits for '),
    write(Damage), write(' damage.'), nl,
    print_target_hp(Name, OpponentName, RemainingHP).
print_action_outcome(Name, _OpponentName, charge, charge_miss) :-
    !,
    write(Name), write(' charges into melee range but misses.'), nl.
print_action_outcome(Name, _OpponentName, taunt, taunt_success(Forced)) :-
    !,
    write(Name), write(' taunts successfully. '),
    write('The opponent is forced to attempt '), write(Forced),
    write('.'), nl.
print_action_outcome(Name, _OpponentName, taunt, taunt_failed) :-
    !,
    write(Name), write(' taunts, but the taunt fails.'), nl.
print_action_outcome(Name, _OpponentName, rest, rested(Restored, _)) :-
    !,
    write(Name), write(' rests and restores '), write(Restored),
    write(' energy.'), nl.
print_action_outcome(Name, _OpponentName, use(healing_potion), healed(Healed, NewHP)) :-
    !,
    write(Name), write(' drinks a healing potion and restores '),
    write(Healed), write(' HP.'), nl,
    write('HP is now '), write(NewHP), write('. '),
    write('Potion use this fight: 1/1'), nl.
print_action_outcome(Name, _OpponentName, Action, _) :-
    write(Name), write(' uses '), write(Action), write('.'), nl.

% Sisa HP pembela: siapa pun yang bukan penyerang.
print_target_hp(AttackerName, OpponentName, RemainingHP) :-
    player_identity(AttackerName),
    !,
    write(OpponentName), write(' has '), write(RemainingHP),
    write(' HP remaining.'), nl.
print_target_hp(_, _, RemainingHP) :-
    player_identity(TargetName),
    write(TargetName), write(' has '), write(RemainingHP),
    write(' HP remaining.'), nl.

current_opponent_name(Name) :-
    battle_state(OpponentID, _, _, _, _, _, _, _),
    !,
    opponent(OpponentID, Name, _, _, _, _, _, _, _, _, _).
current_opponent_name('The opponent').

% --- Layar -------------------------------------------------------------

print_status :-
    player_identity(Name),
    player_stats(Strength, Accuracy, Defense, Vitality, Stamina, Charisma),
    player_resources(HP, MaximumHP, Energy, MaximumEnergy),
    player_progress(Level, Experience, Gold, Points, _, Rounds),
    player_equipment(WeaponID, ArmorID),
    nl,
    write(Name), write(' - Level '), write(Level), nl,
    print_experience_line(Level, Experience),
    write('Gold            : '), write(Gold), nl,
    write('Unspent points  : '), write(Points), nl,
    write('Strength        : '), write(Strength), nl,
    write('Accuracy        : '), write(Accuracy), nl,
    write('Defense         : '), write(Defense), nl,
    write('Vitality        : '), write(Vitality), nl,
    write('Stamina         : '), write(Stamina), nl,
    write('Charisma        : '), write(Charisma), nl,
    write('HP              : '), write(HP), write('/'), write(MaximumHP), nl,
    write('Energy          : '), write(Energy), write('/'),
    write(MaximumEnergy), nl,
    write('Weapon          : '), write(WeaponID), nl,
    write('Armor           : '), write(ArmorID), nl,
    write('Rounds fought   : '), write(Rounds), nl.

print_experience_line(Level, Experience) :-
    NextLevel is Level + 1,
    xp_threshold(NextLevel, Required, _),
    !,
    write('XP              : '), write(Experience), write('/'),
    write(Required), nl.
print_experience_line(_, Experience) :-
    write('XP              : '), write(Experience),
    write(' (maximum level)'), nl.

print_inventory :-
    player_inventory(Inventory),
    player_equipment(WeaponID, ArmorID),
    weapon(WeaponID, MinimumDamage, MaximumDamage, _, _),
    armor(ArmorID, Reduction, _, _),
    count_items(healing_potion, Inventory, Potions),
    consumable(healing_potion, Heal, _, Limit),
    nl,
    write('Weapon  : '), write(WeaponID),
    write(' (damage '), write(MinimumDamage), write('-'),
    write(MaximumDamage), write(')'), nl,
    write('Armor   : '), write(ArmorID),
    write(' (reduction '), write(Reduction), write(')'), nl,
    write('Potions : '), write(Potions), write('/'), write(Limit),
    write(' healing_potion (heals '), write(Heal), write(')'), nl.

print_opponent :-
    player_progress(_, _, _, _, OpponentIndex, _),
    opponent_order(OpponentIndex, OpponentID),
    opponent(OpponentID, Name, _, _, _, Vitality, Stamina, _,
             _, ArmorID, Profile),
    maximum_hp(Vitality, MaximumHP),
    maximum_energy(Stamina, MaximumEnergy),
    opponent_reward(OpponentID, BaseGold, Experience),
    nl,
    write('Next opponent: '), write(Name), nl,
    write('Style        : '), write(Profile), nl,
    write('Known armor  : '), write(ArmorID), nl,
    write('Expected HP  : '), write(MaximumHP), nl,
    write('Expected EN  : '), write(MaximumEnergy), nl,
    write('Base reward  : '), write(BaseGold), write(' gold, '),
    write(Experience), write(' XP'), nl.

print_catalog :-
    nl,
    write('The arena market offers:'), nl,
    print_catalog_items.

% Konsep wajib: fail - failure-driven loop: ambil satu solusi katalog, cetak,
% lalu paksa backtrack ke solusi berikutnya sampai habis.
print_catalog_items :-
    catalog_item(ID, Effect, BasePrice, CurrentPrice, Status),
    print_catalog_line(ID, Effect, BasePrice, CurrentPrice, Status),
    fail.
print_catalog_items :-
    player_progress(_, _, Gold, _, _, _),
    nl,
    write('Your gold: '), write(Gold), nl.

print_catalog_line(ID, Effect, BasePrice, CurrentPrice, Status) :-
    write('  '), write(ID),
    write('  '), print_catalog_effect(Effect),
    write('  base '), write(BasePrice),
    write('  price '), write(CurrentPrice),
    write('  ['), print_catalog_status(Status), write(']'), nl.

print_catalog_effect(damage(Minimum, Maximum)) :-
    !,
    write('damage '), write(Minimum), write('-'), write(Maximum).
print_catalog_effect(armor(Reduction)) :-
    !,
    write('armor '), write(Reduction).
print_catalog_effect(heals(Amount)) :-
    write('heals '), write(Amount).

print_catalog_status(equipped) :-
    !,
    write('equipped').
print_catalog_status(owned(Count)) :-
    !,
    write('owned '), write(Count).
print_catalog_status(_) :-
    write('available').

print_battle_status :-
    player_identity(Name),
    player_resources(HP, MaximumHP, Energy, MaximumEnergy),
    battle_state(OpponentID, OpponentHP, OpponentMaxHP, OpponentEnergy,
                 OpponentMaxEnergy, Distance, Round, _),
    opponent(OpponentID, OpponentName, _, _, _, _, _, _, _, _, _),
    distance_label(Distance, DistanceLabel),
    battle_state_label(Label),
    nl,
    write('=== ROUND '), write(Round), write(' ==='), nl,
    write(Name), write(' : '), write(HP), write('/'), write(MaximumHP),
    write(' HP | '), write(Energy), write('/'), write(MaximumEnergy),
    write(' EN'), nl,
    write(OpponentName), write(' : '), write(OpponentHP), write('/'),
    write(OpponentMaxHP), write(' HP | '), write(OpponentEnergy),
    write('/'), write(OpponentMaxEnergy), write(' EN'), nl,
    write('Distance   : '), write(Distance), write(' meter(s) - '),
    write(DistanceLabel), nl,
    write('State      : '), write(Label), nl,
    print_sudden_death_notice.

distance_label(1, 'MELEE') :-
    !.
distance_label(Distance, 'NEAR') :-
    Distance =< 3,
    !.
distance_label(_, 'FAR').

battle_state_label('SUDDEN DEATH') :-
    sudden_death,
    !.
battle_state_label('NORMAL').

print_sudden_death_notice :-
    sudden_death,
    !,
    write('All damage is increased by 25%.'), nl,
    write('Healing potions are disabled.'), nl.
print_sudden_death_notice.

print_unspent_points_warning :-
    player_progress(_, _, _, Points, _, _),
    Points > 0,
    !,
    write('You have unspent stat points. You may still fight.'), nl.
print_unspent_points_warning.

print_between_fights_summary :-
    player_resources(HP, MaximumHP, Energy, MaximumEnergy),
    player_progress(_, _, _, _, OpponentIndex, _),
    nl,
    write('HP and energy were fully restored to '),
    write(HP), write('/'), write(MaximumHP), write(' HP and '),
    write(Energy), write('/'), write(MaximumEnergy), write(' EN.'), nl,
    print_next_opponent_line(OpponentIndex).

print_next_opponent_line(OpponentIndex) :-
    opponent_order(OpponentIndex, OpponentID),
    opponent(OpponentID, Name, _, _, _, _, _, _, _, _, _),
    !,
    write('Next opponent: '), write(Name), nl.
print_next_opponent_line(_).

% --- Narasi ------------------------------------------------------------

print_opponent_introduction :-
    battle_state(OpponentID, _, _, _, _, _, _, _),
    print_opponent_intro_text(OpponentID).

print_opponent_intro_text(tiber) :-
    !,
    nl,
    write('Tiber the Unscarred enters with a borrowed sword.'), nl,
    nl,
    write('"They promised my first opponent would be weaker."'), nl,
    nl,
    write('The gate closes behind both of you.'), nl.
print_opponent_intro_text(brakka) :-
    !,
    nl,
    write('Brakka the Bull strikes his gladius against his shield.'), nl,
    nl,
    write('"The first fight made you a contender.'), nl,
    write('This one decides whether you remain one."'), nl.
print_opponent_intro_text(cassia) :-
    !,
    nl,
    write('Cassia the Viper studies your equipment '),
    write('before drawing her spear.'), nl,
    nl,
    write('"Strength is useful. Predictability is fatal."'), nl,
    nl,
    write('The reigning Arena Champion salutes.'), nl.
print_opponent_intro_text(varro) :-
    !,
    nl,
    write('Emperor Varro descends from the imperial balcony '),
    write('in full armor.'), nl,
    nl,
    write('"Vharos needs champions. It does not need free champions."'), nl,
    nl,
    write('He draws the blade that ended every previous tournament.'), nl.
print_opponent_intro_text(_).

print_opponent_defeat_text(tiber) :-
    !,
    nl,
    write('Tiber drops his sword and raises both hands.'), nl,
    nl,
    write('"I have decided scars are not for me."'), nl,
    nl,
    write('You are now a registered contender.'), nl.
print_opponent_defeat_text(brakka) :-
    !,
    nl,
    write('Brakka falls to one knee, too exhausted to lift his weapon.'), nl,
    nl,
    write('The crowd speaks your name for the first time.'), nl.
print_opponent_defeat_text(cassia) :-
    !,
    nl,
    write('Cassia plants her spear in the sand and steps away.'), nl,
    nl,
    write('"The title is yours. The freedom is not."'), nl,
    nl,
    write('The imperial gate opens.'), nl.
print_opponent_defeat_text(varro) :-
    !,
    nl,
    write('Varro''s blade lands in the sand before he does.'), nl,
    nl,
    write('For one breath, the arena is silent.'), nl,
    write('Then every gate in Vharos opens.'), nl.
print_opponent_defeat_text(_).

% --- Ringkasan ---------------------------------------------------------

print_victory_summary :-
    player_identity(Name),
    player_progress(Level, _, Gold, _, _, Rounds),
    player_resources(HP, MaximumHP, _, _),
    player_equipment(WeaponID, ArmorID),
    fights_won(FightsWon),
    nl,
    print_rule,
    write('              TOURNAMENT COMPLETE'), nl,
    print_rule,
    nl,
    write('Champion        : '), write(Name), nl,
    write('Fights won      : '), write(FightsWon), write('/4'), nl,
    write('Total rounds    : '), write(Rounds), nl,
    write('Final level     : '), write(Level), nl,
    write('Final HP        : '), write(HP), write('/'), write(MaximumHP), nl,
    write('Gold remaining  : '), write(Gold), nl,
    write('Weapon          : '), write(WeaponID), nl,
    write('Armor           : '), write(ArmorID), nl,
    nl,
    write('You carry the Iron Laurel through the open gates.'), nl,
    write('Vharos has a champion it can no longer imprison.'), nl,
    nl,
    write('Type start. for a new run, or halt. to leave GNU Prolog.'), nl.

print_defeat_summary :-
    player_identity(Name),
    player_progress(Level, _, Gold, _, OpponentIndex, Rounds),
    fights_won(FightsWon),
    nl,
    print_rule,
    write('                    DEFEAT'), nl,
    print_rule,
    nl,
    print_defeat_line(Name, OpponentIndex),
    nl,
    write('Fights won     : '), write(FightsWon), write('/4'), nl,
    write('Total rounds   : '), write(Rounds), nl,
    write('Level          : '), write(Level), nl,
    write('Gold remaining : '), write(Gold), nl,
    nl,
    write('Use load_game(slot1). to return to your last checkpoint.'), nl,
    write('No reward was granted for the lost fight.'), nl.

print_defeat_line(Name, OpponentIndex) :-
    opponent_order(OpponentIndex, OpponentID),
    opponent(OpponentID, OpponentName, _, _, _, _, _, _, _, _, _),
    !,
    write(Name), write(' was defeated by '), write(OpponentName),
    write('.'), nl.
print_defeat_line(Name, _) :-
    write(Name), write(' was defeated.'), nl.

print_quit_warning :-
    write('You leave the arena. '),
    write('Unsaved progress since your last save_game is lost.'), nl.

% --- Bantuan -----------------------------------------------------------

print_help :-
    game_phase(Phase),
    nl,
    write('Available commands ('), write(Phase), write('):'), nl,
    print_help_for(Phase),
    nl,
    write('Every command ends with a period.'), nl.

print_help_for(tournament_menu) :-
    !,
    write('  status.            show attributes, resources and gold'), nl,
    write('  inventory.         show equipment and potions'), nl,
    write('  opponent.          show the next opponent'), nl,
    write('  train(Attribute).  spend one unspent stat point'), nl,
    write('  shop.              enter the arena market'), nl,
    write('  fight.             start the next battle'), nl,
    write('  save_game(Slot).   save to slot1, slot2 or slot3'), nl,
    write('  load_game(Slot).   load a saved slot'), nl,
    write('  help.              show this list'), nl,
    write('  quit.              leave the arena'), nl.
print_help_for(shop) :-
    !,
    write('  catalog.           list items and prices'), nl,
    write('  buy(Item).         purchase and auto-equip an item'), nl,
    write('  leave_shop.        return to the tournament hall'), nl,
    write('  status.            show attributes, resources and gold'), nl,
    write('  inventory.         show equipment and potions'), nl,
    write('  save_game(Slot).   save to slot1, slot2 or slot3'), nl,
    write('  load_game(Slot).   load a saved slot'), nl,
    write('  help.              show this list'), nl,
    write('  quit.              leave the arena'), nl.
print_help_for(battle) :-
    !,
    write('  battle_status.        show HP, energy, distance and round'), nl,
    write('  quick_attack.         3 EN, accurate, lower damage'), nl,
    write('  normal_attack.        5 EN, balanced'), nl,
    write('  power_attack.         9 EN, inaccurate, highest damage'), nl,
    write('  charge.               6 EN, close 2 meters'), nl,
    write('  taunt.                2 EN, force the opponent''s next move'),
    nl,
    write('  rest.                 0 EN, recover energy'), nl,
    write('  use(healing_potion).  heal 25 HP, once per fight'), nl,
    write('  status.               show attributes and resources'), nl,
    write('  inventory.            show equipment and potions'), nl,
    write('  help.                 show this list'), nl,
    write('  quit.                 leave the arena'), nl.
print_help_for(_) :-
    write('  start.             create a new gladiator'), nl,
    write('  load_game(Slot).   load slot1, slot2 or slot3'), nl,
    write('  help.              show this list'), nl.
