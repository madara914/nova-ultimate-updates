-- NOVA ULTIMATE Telemetry Sender 11.4
-- Somente leitura de FPS/ping e envio para o painel local. Nao altera o jogo.
local VERSION = "11.4.0"
local ENDPOINT = "http://127.0.0.1:8765/metrics"
local INTERVAL = 2
if _G.__NOVA_TELEMETRY_RUNNING then warn("[NOVA] Emissor ja esta ativo."); return end
_G.__NOVA_TELEMETRY_RUNNING = true
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local player = Players.LocalPlayer
local httpName, httpFn
local function register(name, fn)
    if type(fn) == "function" and not httpFn then httpName, httpFn = name, fn end
end
pcall(function() register("request", request) end)
pcall(function() register("http_request", http_request) end)
pcall(function() register("syn.request", syn and syn.request) end)
pcall(function() register("http.request", http and http.request) end)
pcall(function() register("fluxus.request", fluxus and fluxus.request) end)
pcall(function() register("krnl.request", krnl and krnl.request) end)
pcall(function()
    local env = (getgenv and getgenv()) or _G
    register("executor.request", env and env.request)
end)
if not httpFn then
    warn("[NOVA] API HTTP nao encontrada. Verifique se o executor permite requisicoes HTTP locais.")
    _G.__NOVA_TELEMETRY_RUNNING = nil
    return
end
local frames, fpsValue, lastFps = 0, 0, os.clock()
local frameConnection = RunService.RenderStepped:Connect(function()
    frames += 1
    local now = os.clock()
    if now - lastFps >= 1 then fpsValue = math.floor(frames / (now-lastFps) + 0.5); frames=0; lastFps=now end
end)
local gameName = "Roblox"
task.spawn(function()
    local ok, info = pcall(function() return MarketplaceService:GetProductInfo(game.PlaceId) end)
    if ok and info and info.Name then gameName=tostring(info.Name):sub(1,70) end
end)
local function getPingMs()
    local ok,v=pcall(function() return player:GetNetworkPing()*1000 end)
    if ok and type(v)=="number" and v>=0 then return math.floor(v+0.5) end
    local ok2,v2=pcall(function() return Stats.Network.ServerStatsItem["Data Ping"]:GetValue() end)
    if ok2 and type(v2)=="number" and v2>=0 then return math.floor(v2+0.5) end
    return nil
end
local function send(payload)
    local body=HttpService:JSONEncode(payload)
    local options={Url=ENDPOINT,URL=ENDPOINT,Method="POST",method="POST",Headers={["Content-Type"]="application/json"},Body=body,body=body}
    local ok,response=pcall(function() return httpFn(options) end)
    if not ok then return false,tostring(response) end
    if type(response)=="table" then
        local code=tonumber(response.StatusCode or response.Status or response.status_code)
        if code and code>=200 and code<300 then return true end
        if code then return false,"HTTP "..tostring(code) end
        if response.Success==true or response.success==true then return true end
        return false,tostring(response.Body or response.body or response.Error or response.error or "resposta sem status")
    end
    if response==true then return true end
    return false,"resposta inesperada do executor"
end
print("[NOVA "..VERSION.."] Telemetria ativa via "..tostring(httpName).."; destino localhost")
local failures,lastWarn=0,0
while _G.__NOVA_TELEMETRY_RUNNING do
    if not player or not player.Parent then player=Players.LocalPlayer end
    local payload={fps=fpsValue,ping=getPingMs(),player=player and player.Name or "--",placeId=tostring(game.PlaceId),game=gameName,sender=VERSION,sentAt=os.time()}
    local ok,err=send(payload)
    if ok then
        if failures>0 then print("[NOVA] Telemetria restabelecida.") end
        failures=0
    else
        failures=math.min(failures+1,6)
        if os.clock()-lastWarn>=10 then
            warn("[NOVA] Envio falhou ("..tostring(httpName).."): "..tostring(err)..". Tentarei novamente automaticamente.")
            lastWarn=os.clock()
        end
    end
    task.wait(math.min(12,INTERVAL*(failures>0 and math.min(failures+1,6) or 1)))
end
if frameConnection then frameConnection:Disconnect() end
_G.__NOVA_TELEMETRY_RUNNING=nil
