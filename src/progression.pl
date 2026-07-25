% Swords and Sandals - hadiah, kenaikan level, latihan, dan state akhir.
%
% Semua yang mengubah pemain di antara pertarungan ada di sini: uang hadiah,
% ambang experience, pemakaian poin atribut, dan peralihan keluar dari
% pertarungan yang selesai.

% --- Hadiah ------------------------------------------------------------

% award_current_opponent(Gold, XP) membayar hadiah lawan yang baru dikalahkan.
% Charisma dibaca saat pertarungan selesai supaya poin yang dipakai di tengah
% permainan ikut terhitung. Kenaikan level diproses belakangan karena satu
% hadiah besar bisa melewati lebih dari satu ambang.
%
% Lawannya diambil dari indeks progres, bukan dari battle state, supaya hadiah
% tetap terdefinisi walaupun battle state sudah dibersihkan.
award_current_opponent(GoldGained, ExperienceGained) :-
    player_progress(Level, Experience, Gold, Points, OpponentIndex, Rounds),
    opponent_order(OpponentIndex, OpponentID),
    opponent_reward(OpponentID, BaseGold, ExperienceGained),
    player_stats(_, _, _, _, _, Charisma),
    GoldGained is BaseGold + Charisma * 5,
    NewExperience is Experience + ExperienceGained,
    NewGold is Gold + GoldGained,
    set_player_progress(Level, NewExperience, NewGold, Points,
                        OpponentIndex, Rounds),
    apply_level_thresholds.

% Konsep wajib: rekursi - naikkan level, berikan poinnya, lalu panggil diri
% sendiri lagi supaya satu hadiah besar bisa melewati beberapa ambang sekaligus.
% Cut mengunci ambang yang memang terpenuhi, klausa kedua jadi base case.
apply_level_thresholds :-
    player_progress(Level, Experience, Gold, Points, OpponentIndex, Rounds),
    NextLevel is Level + 1,
    xp_threshold(NextLevel, RequiredExperience, AwardedPoints),
    Experience >= RequiredExperience,
    !,
    NewPoints is Points + AwardedPoints,
    set_player_progress(NextLevel, Experience, Gold, NewPoints,
                        OpponentIndex, Rounds),
    apply_level_thresholds.
apply_level_thresholds.

% --- Latihan -----------------------------------------------------------

% train(Attribute) memakai satu poin yang belum terpakai. Tiap guard mencetak
% alasannya lalu gagal tanpa mengubah state.
train(Attribute) :-
    trainable_attribute(Attribute),
    game_phase(Phase),
    training_phase(Phase),
    player_progress(_, _, _, Points, _, _),
    Points > 0,
    attribute_value(Attribute, Current),
    Current < 10,
    !,
    NewValue is Current + 1,
    apply_attribute(Attribute, NewValue),
    spend_training_point,
    refresh_trained_resources(Attribute),
    report_training(Attribute, Current, NewValue).
train(Attribute) :-
    report_training_error(Attribute).

trainable_attribute(strength).
trainable_attribute(accuracy).
trainable_attribute(defense).
trainable_attribute(vitality).
trainable_attribute(stamina).
trainable_attribute(charisma).

% Latihan hanya kegiatan di antara pertarungan.
training_phase(tournament_menu).
training_phase(shop).

attribute_value(strength, Value) :-
    player_stats(Value, _, _, _, _, _).
attribute_value(accuracy, Value) :-
    player_stats(_, Value, _, _, _, _).
attribute_value(defense, Value) :-
    player_stats(_, _, Value, _, _, _).
attribute_value(vitality, Value) :-
    player_stats(_, _, _, Value, _, _).
attribute_value(stamina, Value) :-
    player_stats(_, _, _, _, Value, _).
attribute_value(charisma, Value) :-
    player_stats(_, _, _, _, _, Value).

apply_attribute(strength, Value) :-
    player_stats(_, Accuracy, Defense, Vitality, Stamina, Charisma),
    set_player_stats(Value, Accuracy, Defense, Vitality, Stamina, Charisma).
apply_attribute(accuracy, Value) :-
    player_stats(Strength, _, Defense, Vitality, Stamina, Charisma),
    set_player_stats(Strength, Value, Defense, Vitality, Stamina, Charisma).
apply_attribute(defense, Value) :-
    player_stats(Strength, Accuracy, _, Vitality, Stamina, Charisma),
    set_player_stats(Strength, Accuracy, Value, Vitality, Stamina, Charisma).
apply_attribute(vitality, Value) :-
    player_stats(Strength, Accuracy, Defense, _, Stamina, Charisma),
    set_player_stats(Strength, Accuracy, Defense, Value, Stamina, Charisma).
apply_attribute(stamina, Value) :-
    player_stats(Strength, Accuracy, Defense, Vitality, _, Charisma),
    set_player_stats(Strength, Accuracy, Defense, Vitality, Value, Charisma).
apply_attribute(charisma, Value) :-
    player_stats(Strength, Accuracy, Defense, Vitality, Stamina, _),
    set_player_stats(Strength, Accuracy, Defense, Vitality, Stamina, Value).

spend_training_point :-
    player_progress(Level, Experience, Gold, Points, OpponentIndex, Rounds),
    NewPoints is Points - 1,
    set_player_progress(Level, Experience, Gold, NewPoints,
                        OpponentIndex, Rounds).

% Vitality dan Stamina mengubah nilai maksimum, dan di antara pertarungan nilai
% saat ini diisi penuh sampai maksimum baru.
refresh_trained_resources(vitality) :-
    !,
    player_stats(_, _, _, Vitality, Stamina, _),
    maximum_hp(Vitality, MaximumHP),
    maximum_energy(Stamina, MaximumEnergy),
    player_resources(_, _, CurrentEnergy, _),
    clamp(CurrentEnergy, 0, MaximumEnergy, NewEnergy),
    set_player_resources(MaximumHP, MaximumHP, NewEnergy, MaximumEnergy).
refresh_trained_resources(stamina) :-
    !,
    player_stats(_, _, _, Vitality, Stamina, _),
    maximum_hp(Vitality, MaximumHP),
    maximum_energy(Stamina, MaximumEnergy),
    player_resources(CurrentHP, _, _, _),
    clamp(CurrentHP, 0, MaximumHP, NewHP),
    set_player_resources(NewHP, MaximumHP, MaximumEnergy, MaximumEnergy).
refresh_trained_resources(_).

report_training(Attribute, Old, New) :-
    attribute_label(Attribute, Label),
    write(Label), write(' increased from '), write(Old),
    write(' to '), write(New), write('.'), nl,
    player_progress(_, _, _, Points, _, _),
    write('Unspent stat points: '), write(Points), nl.

attribute_label(strength, 'Strength').
attribute_label(accuracy, 'Accuracy').
attribute_label(defense, 'Defense').
attribute_label(vitality, 'Vitality').
attribute_label(stamina, 'Stamina').
attribute_label(charisma, 'Charisma').

% Konsep wajib: fail - jelaskan, lalu gagal tanpa menyentuh state.
report_training_error(Attribute) :-
    \+ trainable_attribute(Attribute),
    !,
    write('Unknown attribute: '), write(Attribute), write('.'), nl,
    fail.
report_training_error(_) :-
    game_phase(battle),
    !,
    write('You cannot train during a battle.'), nl,
    fail.
report_training_error(_) :-
    player_progress(_, _, _, 0, _, _),
    !,
    write('No unspent stat points.'), nl,
    fail.
report_training_error(Attribute) :-
    attribute_value(Attribute, 10),
    !,
    attribute_label(Attribute, Label),
    write(Label), write(' is already at the maximum of 10.'), nl,
    fail.
report_training_error(_) :-
    write('Training is unavailable right now.'), nl,
    fail.

% --- Penyelesaian pertarungan ------------------------------------------

% Jumlah lawan yang sudah dikalahkan. Sesudah kemenangan terakhir indeks lawan
% tetap 4, jadi yang membedakan "Varro berikutnya" dan "Varro sudah kalah"
% adalah fase victory.
fights_won(4) :-
    game_phase(victory),
    !.
fights_won(Count) :-
    player_progress(_, _, _, _, OpponentIndex, _),
    Count is OpponentIndex - 1.

% resolve_battle_victory/0 membayar hadiah, membuka nama berikutnya di tangga,
% membersihkan pertarungan, dan memulihkan pemain untuk pertarungan berikutnya.
resolve_battle_victory :-
    game_phase(battle),
    current_opponent(OpponentID),
    award_current_opponent(_, _),
    advance_opponent_index(OpponentID),
    clear_battle_state,
    clear_forced_enemy_action,
    clear_forced_player_action,
    restore_player_between_fights,
    victory_phase_for(OpponentID, Phase),
    set_game_phase(Phase).

% Konsep wajib: cut - lawan terakhir dikunci ke klausa victory, bukan membuka
% pertarungan kelima yang memang tidak ada.
advance_opponent_index(varro) :-
    !.
advance_opponent_index(_) :-
    player_progress(Level, Experience, Gold, Points, OpponentIndex, Rounds),
    NextIndex is OpponentIndex + 1,
    set_player_progress(Level, Experience, Gold, Points, NextIndex, Rounds).

victory_phase_for(varro, victory) :-
    !.
victory_phase_for(_, tournament_menu).

restore_player_between_fights :-
    player_stats(_, _, _, Vitality, Stamina, _),
    maximum_hp(Vitality, MaximumHP),
    maximum_energy(Stamina, MaximumEnergy),
    set_player_resources(MaximumHP, MaximumHP, MaximumEnergy, MaximumEnergy).

% resolve_battle_defeat/0 tidak memberi hadiah apa pun. Progres dan save file
% dibiarkan apa adanya supaya pemain masih bisa load checkpoint terakhirnya.
resolve_battle_defeat :-
    game_phase(battle),
    player_resources(_, MaximumHP, Energy, MaximumEnergy),
    set_player_resources(0, MaximumHP, Energy, MaximumEnergy),
    clear_battle_state,
    clear_forced_enemy_action,
    clear_forced_player_action,
    set_game_phase(defeat).
