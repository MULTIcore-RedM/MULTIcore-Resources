-- ============================================================
-- MULTIpoker :: seats (shared)
-- The same answers on the server and the client: how many players a
-- table takes and which chair each seat number uses.
-- GPL v3, part of MULTIcore by RINGO (RINGOscripting).
-- ============================================================

MPSeats = {}

--- Chairs a table has: its `seats` list, else 6 around the ring.
function MPSeats.Chairs(def)
    if type(def.seats) == 'table' and #def.seats > 0 then return #def.seats end
    return 6
end

--- Players the table takes: 2 to 6, never more than its chairs.
function MPSeats.Max(def)
    local n = math.floor(tonumber(def.maxPlayers or Config.MaxPlayers) or 6)
    return math.max(2, math.min(n, 6, MPSeats.Chairs(def)))
end

--- Chair number for seat `seat` (1..Max): with fewer players than chairs the seats are spread around.
function MPSeats.Chair(def, seat)
    local chairs, max = MPSeats.Chairs(def), MPSeats.Max(def)
    return math.floor((seat - 1) * chairs / max) + 1
end
