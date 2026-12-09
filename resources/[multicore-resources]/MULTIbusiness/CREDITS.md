# Credits for MULTIbusiness

MULTIbusiness is GPL v3, part of MULTIcore by RINGO (RINGOscripting). It is original MULTIcore code.
No code from RSG, VORP or any paid script is used. It is not affiliated with or endorsed by the RSG team.

## MULTIcore's own code
- The shop screen for customers (`html/index.html`, `html/app.js`, `html/style.css`) is MULTIstores' store screen,
  changed for player shops. The way items and money move (MULTIinventory `CanAdd / AddItem / RemoveItem`, MULTIcore
  `AddMoney / RemoveMoney`), the spam guard and the server distance check follow MULTIstores.
- The manage screen (`html/manage.js`, `html/manage.css`) uses RINGO's leather and gold screen style.

## Game data
- Counter spots in `config/shops.lua` are door positions from MULTIdoors' `data/doors.lua`, which comes from
  femga's rdr3_discoveries door list (https://github.com/femga/rdr3_discoveries). Not checked in game yet.
- The blip style value (`Config.Blips.Style`) and the blip texture name `blip_shop_store` are the ones RSG v2 scripts
  and MULTIstores use; `_SET_BLIP_NAME` was checked against femga `natives.json`.

## Fonts
- The manage screen loads Roboto from Google Fonts (Apache License 2.0). Without internet it falls back to the
  system font.
