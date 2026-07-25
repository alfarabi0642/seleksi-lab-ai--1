% Swords and Sandals - pasar arena.
%
% Toko hanya melayani pembelian, dan barang yang dibeli langsung dipasang.
% Menjual, memasang manual, dan syarat item tidak ada di sini.

enter_shop :-
    game_phase(tournament_menu),
    set_game_phase(shop).

leave_shop :-
    game_phase(shop),
    set_game_phase(tournament_menu).

% --- Harga -------------------------------------------------------------

% Charisma memberi diskon 2% per poin, dibatasi maksimum 20%.
discount_percent(Charisma, Discount) :-
    Raw is Charisma * 2,
    clamp(Raw, 0, 20, Discount).

% Perlengkapan awal gratis tetap gratis; sisanya minimal 1 gold.
discounted_price(0, _, 0) :-
    !.
discounted_price(BasePrice, Charisma, FinalPrice) :-
    discount_percent(Charisma, Discount),
    Discounted is (BasePrice * (100 - Discount)) // 100,
    clamp(Discounted, 1, BasePrice, FinalPrice).

% --- Katalog -----------------------------------------------------------

% catalog_item(ID, Efek, HargaDasar, HargaSaatIni, Status).
% Yang ditampilkan hanya item dengan ketersediaan `player`. Senjata khusus
% musuh seperti arena_spear tetap ada di data.pl untuk hitungan damage, tapi
% tidak pernah muncul di katalog.
catalog_item(ID, Effect, BasePrice, CurrentPrice, Status) :-
    weapon(ID, MinimumDamage, MaximumDamage, BasePrice, player),
    Effect = damage(MinimumDamage, MaximumDamage),
    current_charisma(Charisma),
    discounted_price(BasePrice, Charisma, CurrentPrice),
    item_status(ID, Status).
catalog_item(ID, Effect, BasePrice, CurrentPrice, Status) :-
    armor(ID, Reduction, BasePrice, player),
    Effect = armor(Reduction),
    current_charisma(Charisma),
    discounted_price(BasePrice, Charisma, CurrentPrice),
    item_status(ID, Status).
catalog_item(ID, Effect, BasePrice, CurrentPrice, Status) :-
    consumable(ID, HealAmount, BasePrice, _),
    Effect = heals(HealAmount),
    current_charisma(Charisma),
    discounted_price(BasePrice, Charisma, CurrentPrice),
    item_status(ID, Status).

current_charisma(Charisma) :-
    player_stats(_, _, _, _, _, Charisma).

item_status(ID, equipped) :-
    player_equipment(Weapon, Armor),
    (   ID == Weapon
    ;   ID == Armor
    ),
    !.
item_status(ID, owned(Count)) :-
    consumable(ID, _, _, _),
    !,
    player_inventory(Inventory),
    count_items(ID, Inventory, Count).
item_status(_, available).

% Konsep wajib: rekursi - hitung entri inventory yang cocok dengan menelusuri
% list satu kali.
count_items(_, [], 0).
count_items(Item, [Item|Tail], Count) :-
    !,
    count_items(Item, Tail, Rest),
    Count is Rest + 1.
count_items(Item, [_|Tail], Count) :-
    count_items(Item, Tail, Count).

% --- Pembelian ---------------------------------------------------------

% buy(Item) memvalidasi semuanya sebelum satu keping gold pun berpindah.
%
% Konsep wajib: cut - pembelian yang lolos semua guard dikunci di sini, supaya
% kegagalan di tengah proses tidak jatuh ke klausa error dan mencetak alasan
% kedua yang keliru.
buy(Item) :-
    game_phase(shop),
    purchasable_item(Item, BasePrice),
    current_charisma(Charisma),
    discounted_price(BasePrice, Charisma, Price),
    player_progress(_, _, Gold, _, _, _),
    Gold >= Price,
    purchase_allowed(Item),
    !,
    spend_gold(Price),
    apply_purchase(Item),
    report_purchase(Item, Price).
buy(Item) :-
    report_purchase_error(Item).

% Perlengkapan awal sudah dimiliki sejak awal dan harganya 0, jadi tidak
% ditawarkan di katalog.
purchasable_item(Item, BasePrice) :-
    weapon(Item, _, _, BasePrice, player),
    BasePrice > 0.
purchasable_item(Item, BasePrice) :-
    armor(Item, _, BasePrice, player),
    BasePrice > 0.
purchasable_item(Item, BasePrice) :-
    consumable(Item, _, BasePrice, _).

% Alat yang sudah dipakai ditolak; potion mematuhi batas inventory.
purchase_allowed(Item) :-
    weapon(Item, _, _, _, player),
    !,
    \+ player_equipment(Item, _).
purchase_allowed(Item) :-
    armor(Item, _, _, player),
    !,
    \+ player_equipment(_, Item).
purchase_allowed(Item) :-
    consumable(Item, _, _, Limit),
    !,
    player_inventory(Inventory),
    count_items(Item, Inventory, Count),
    Count < Limit.

spend_gold(Price) :-
    player_progress(Level, Experience, Gold, Points, OpponentIndex, Rounds),
    NewGold is Gold - Price,
    set_player_progress(Level, Experience, NewGold, Points,
                        OpponentIndex, Rounds).

% Senjata atau armor yang dibeli langsung menggantikan yang sedang dipakai.
% Item lamanya hilang karena tidak ada mekanisme jual.
apply_purchase(Item) :-
    weapon(Item, _, _, _, player),
    !,
    player_equipment(_, Armor),
    set_player_equipment(Item, Armor).
apply_purchase(Item) :-
    armor(Item, _, _, player),
    !,
    player_equipment(Weapon, _),
    set_player_equipment(Weapon, Item).
apply_purchase(Item) :-
    consumable(Item, _, _, _),
    !,
    player_inventory(Inventory),
    append(Inventory, [Item], NewInventory),
    set_player_inventory(NewInventory).

report_purchase(Item, Price) :-
    consumable(Item, _, _, Limit),
    !,
    player_inventory(Inventory),
    count_items(Item, Inventory, Count),
    write('Purchased '), write(Item), write(' for '), write(Price),
    write(' gold.'), nl,
    write('Potion inventory: '), write(Count), write('/'), write(Limit), nl,
    report_remaining_gold.
report_purchase(Item, Price) :-
    write('Purchased and equipped '), write(Item), write(' for '),
    write(Price), write(' gold.'), nl,
    report_remaining_gold.

report_remaining_gold :-
    player_progress(_, _, Gold, _, _, _),
    write('Gold remaining: '), write(Gold), nl.

% Konsep wajib: fail - sebutkan alasannya, lalu gagal tanpa memindahkan gold,
% perlengkapan, atau isi inventory.
report_purchase_error(_) :-
    \+ game_phase(shop),
    !,
    write('Command unavailable in the current phase. Enter shop first.'), nl,
    fail.
report_purchase_error(Item) :-
    starter_item(Item),
    !,
    write('Starter equipment cannot be purchased: you already own '),
    write(Item), write('.'), nl,
    fail.
report_purchase_error(Item) :-
    \+ purchasable_item(Item, _),
    !,
    write('Unknown item: '), write(Item), write('.'), nl,
    fail.
report_purchase_error(Item) :-
    weapon(Item, _, _, _, player),
    player_equipment(Item, _),
    !,
    write('You already have '), write(Item), write(' equipped.'), nl,
    fail.
report_purchase_error(Item) :-
    armor(Item, _, _, player),
    player_equipment(_, Item),
    !,
    write('You already have '), write(Item), write(' equipped.'), nl,
    fail.
report_purchase_error(Item) :-
    consumable(Item, _, _, Limit),
    player_inventory(Inventory),
    count_items(Item, Inventory, Count),
    Count >= Limit,
    !,
    write('Potion inventory is full ('), write(Limit), write(' maximum).'),
    nl,
    fail.
report_purchase_error(Item) :-
    purchasable_item(Item, BasePrice),
    current_charisma(Charisma),
    discounted_price(BasePrice, Charisma, Price),
    player_progress(_, _, Gold, _, _, _),
    Gold < Price,
    !,
    write('Insufficient gold.'), nl,
    write('Required: '), write(Price), nl,
    write('Available: '), write(Gold), nl,
    fail.
report_purchase_error(_) :-
    write('That purchase is not available right now.'), nl,
    fail.

starter_item(Item) :-
    weapon(Item, _, _, 0, player),
    !.
starter_item(Item) :-
    armor(Item, _, 0, player).
