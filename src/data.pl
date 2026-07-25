% Swords and Sandals - data permainan yang tak berubah.
%
% Semua fakta di sini statis. Tidak ada predikat di file ini yang assert,
% retract, atau mengubah state. File lain tinggal membaca dari sini, jadi angka
% balancing cuma ada di satu tempat.

% --- Perlengkapan ------------------------------------------------------
% weapon(ID, DamageMinimum, DamageMaksimum, HargaDasar, Ketersediaan).
% Field ketersediaan memisahkan barang toko dari senjata khusus musuh, jadi
% katalog toko tidak butuh list terpisah.
weapon(rusty_sword, 3, 6, 0, player).
weapon(iron_gladius, 5, 9, 60, player).
weapon(battle_axe, 8, 12, 120, player).
weapon(arena_spear, 7, 13, 135, enemy).
weapon(champion_blade, 11, 16, 200, enemy).

% armor(ID, ReduksiDamage, HargaDasar, Ketersediaan).
armor(cloth_wrap, 0, 0, player).
armor(leather_guard, 2, 50, player).
armor(iron_cuirass, 4, 110, player).

% consumable(ID, JumlahHeal, HargaDasar, BatasInventory).
consumable(healing_potion, 25, 30, 2).

% --- Lawan -------------------------------------------------------------
% opponent(ID, NamaTampil, Str, Acc, Def, Vit, Sta, Cha, Senjata, Armor,
%          ProfilDasar).
opponent(tiber, 'Tiber the Unscarred',
         2, 2, 1, 1, 2, 1,
         rusty_sword, cloth_wrap, rookie).
opponent(brakka, 'Brakka the Bull',
         4, 2, 2, 4, 2, 1,
         iron_gladius, leather_guard, aggressive).
opponent(cassia, 'Cassia the Viper',
         3, 4, 3, 3, 4, 4,
         arena_spear, leather_guard, tactical).
opponent(varro, 'Emperor Varro',
         5, 5, 4, 8, 6, 5,
         champion_blade, iron_cuirass, champion).

% Konsep wajib: list - urutan lawan disimpan sebagai fakta berindeks, dibaca
% turnamen satu per satu.
opponent_order(1, tiber).
opponent_order(2, brakka).
opponent_order(3, cassia).
opponent_order(4, varro).

% opponent_reward(ID, GoldDasar, Experience).
opponent_reward(tiber, 60, 40).
opponent_reward(brakka, 100, 70).
opponent_reward(cassia, 160, 100).
opponent_reward(varro, 250, 0).

% --- Progres -----------------------------------------------------------
% xp_threshold(LevelBaru, XPKumulatifDibutuhkan, PoinDiberikan).
xp_threshold(2, 40, 2).
xp_threshold(3, 110, 2).
xp_threshold(4, 210, 2).

% --- Aksi --------------------------------------------------------------
% action(Aksi, BiayaEnergi, PeluangKenaDasar, PembilangDamage,
%        PenyebutDamage).
% Aksi yang tidak memberi damage memakai pembilang 0, jadi caller cukup cocok
% ke satu arity dan tidak perlu bercabang per nama aksi.
action(quick_attack, 3, 80, 3, 4).
action(normal_attack, 5, 65, 1, 1).
action(power_attack, 9, 45, 3, 2).
action(charge, 6, 60, 1, 2).
action(taunt, 2, 0, 0, 1).
action(rest, 0, 0, 0, 1).
action(use(healing_potion), 0, 0, 0, 1).

% --- Kepribadian musuh -------------------------------------------------
% Konsep wajib: list - perilaku musuh diatur list aksi berbobot, bukan urutan
% giliran yang di-hardcode per lawan.
profile_weights(rookie,
    [quick_attack-30, normal_attack-50, power_attack-10, taunt-10]).
profile_weights(aggressive,
    [quick_attack-10, normal_attack-35, power_attack-45, taunt-10]).
profile_weights(tactical,
    [quick_attack-35, normal_attack-30, power_attack-15, taunt-20]).
profile_weights(champion,
    [quick_attack-20, normal_attack-35, power_attack-30, taunt-15]).
profile_weights(enraged,
    [quick_attack-10, normal_attack-25, power_attack-55, taunt-10]).
