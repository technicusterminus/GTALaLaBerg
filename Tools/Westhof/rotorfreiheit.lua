-- Diese Datei ausschließlich als startup.lua in einer separaten Kopie
-- des Wicked-Editors nutzen. Das Flugmodell selbst bleibt im Godot-Projekt.
if audio then audio.SetVolume(0) end
runProcess(function()
    for i=1,3 do update() end
    local f = assert(io.open("rotorfreiheit.txt","w"))
    local ok,err = pcall(function()
        local quelle = assert(io.open("geometrie.txt","r"))
        local radius,hoehe,nabe = quelle:read("*n","*n","*n")
        local kisten = {}
        while true do
            local x,y,z,a,b,c = quelle:read("*n","*n","*n","*n","*n","*n")
            if not x then break end
            table.insert(kisten,AABB(Vector(x,y,z),Vector(a,b,c)))
        end
        quelle:close()
        assert(#kisten >= 14 and radius > 4)
        local function beruehrt(x,y,z)
            local schutz = AABB(Vector(x+nabe-radius,y+hoehe-0.18,z-radius),
                                Vector(x+nabe+radius,y+hoehe+0.18,z+radius))
            for _,k in ipairs(kisten) do
                if k.Intersects(schutz) then return true end
            end
            return false
        end
        for schritt=0,120 do assert(not beruehrt(0,schritt/10,0),"Hindernis beim Start") end
        for schritt=0,80 do assert(not beruehrt(-36+schritt*0.45,0,2),"Hindernis im Hangar") end
        assert(beruehrt(-26,0,9),"Seitliche Hallenwand nicht erkannt")
        assert(beruehrt(16,0,2),"Torpfosten nicht erkannt")
        f:write(("Wicked Engine: %d Quader, Rotor %.3f m, Start 121/121, Halle 81/81, Sperren 2/2\n"):format(#kisten,radius))
    end)
    f:write("ok=",tostring(ok)," ",tostring(err),"\n")
    f:close()
    application.Exit()
end)
