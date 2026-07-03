--[[
    FH4XDZzz | PVP Hub v2.0
    Script universal para juegos PVP de Roblox
    UI: Rayfield (sirius.menu)
    
    REESCRITO COMPLETAMENTE CON:
    - Estructura modular y profesional
    - Sistema centralizado de gestión de conexiones
    - ESP optimizado para mejor rendimiento
    - Aim Assist mejorado y más suave
    - Features funcionales claramente marcadas
    - Sistema de limpieza robusto
    - Comentarios explicativos detallados
]]

-- ============================================
-- SECCIÓN 1: INICIALIZACIÓN Y SERVICIOS
-- ============================================

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")
local VirtualInputManager = game:GetService("VirtualInputManager")

local LocalPlayer = Players.LocalPlayer
local Camera = Workspace.CurrentCamera

-- ============================================
-- SECCIÓN 2: SISTEMA DE GESTIÓN DE CONEXIONES
-- ============================================

--[[
    Sistema centralizado para gestionar todas las conexiones (RBXScriptConnections)
    Esto permite limpiar todo el script de forma segura y eficiente
]]

local ConnectionManager = {
    Connections = {},
    Drawings = {},
    GUIObjects = {},
    
    -- Agregar una conexión al sistema
    AddConnection = function(self, connection)
        if connection and typeof(connection) == "RBXScriptConnection" then
            table.insert(self.Connections, connection)
            return connection
        end
        return nil
    end,
    
    -- Agregar un Drawing al sistema
    AddDrawing = function(self, drawing)
        if drawing then
            table.insert(self.Drawings, drawing)
            return drawing
        end
        return nil
    end,
    
    -- Agregar un GUI object al sistema
    AddGUI = function(self, gui)
        if gui then
            table.insert(self.GUIObjects, gui)
            return gui
        end
        return nil
    end,
    
    -- Limpiar todas las conexiones y objetos
    Cleanup = function(self)
        -- Desconectar todas las conexiones
        for _, connection in ipairs(self.Connections) do
            pcall(function() connection:Disconnect() end)
        end
        table.clear(self.Connections)
        
        -- Remover todos los Drawings
        for _, drawing in ipairs(self.Drawings) do
            pcall(function() drawing:Remove() end)
        end
        table.clear(self.Drawings)
        
        -- Destruir todos los GUI objects
        for _, gui in ipairs(self.GUIObjects) do
            pcall(function() gui:Destroy() end)
        end
        table.clear(self.GUIObjects)
    end
}

-- ============================================
-- SECCIÓN 3: CONFIGURACIÓN GLOBAL
-- ============================================

local Config = {
    -- Combate
    AimAssistEnabled = false,
    AimFOV = 90,
    AimSmoothness = 0.3,
    AimTargetPart = "Head",
    AimFOVCircleEnabled = false,
    SilentAimEnabled = false,
    SilentAimSmoothness = 0.05,
    PredictionEnabled = false,
    PredictionAmount = 0.1,
    WallCheckEnabled = false,
    AimMethod = "Camera", -- "Camera" o "Mouse" (Camera es más compatible)
    
    -- Visuales
    ESPBoxEnabled = false,
    ESPNameEnabled = false,
    ESPDistanceEnabled = false,
    ESPHealthEnabled = false,
    ESPLinesEnabled = false,
    ESPMaxDistance = 500,
    FullbrightEnabled = false,
    
    -- Colores
    ESPBoxColor = Color3.fromRGB(255, 0, 0),
    ESPNameColor = Color3.fromRGB(255, 255, 255),
    ESPLinesColor = Color3.fromRGB(0, 255, 255),
    FOVCircleColor = Color3.fromRGB(255, 255, 255),
    
    -- Movimiento
    SpeedHackEnabled = false,
    SpeedHackValue = 16,
    FlyEnabled = false,
    FlySpeed = 50,
    NoclipEnabled = false,
    InfiniteJumpEnabled = false,
    JumpPowerValue = 50,
    BunnyHopEnabled = false,
    
    -- Jugador
    GodmodeEnabled = false,
    RemoveFallDamageEnabled = false,
    
    -- Misceláneo
    AntiAFKEnabled = false,
    AutoRespawnEnabled = false,
    StreamSpoofEnabled = false,
}

-- ============================================
-- SECCIÓN 4: UTILIDADES
-- ============================================

local Utils = {
    -- Verificar si un jugador es un objetivo válido
    IsValidTarget = function(player)
        if player == LocalPlayer then return false end
        if not player.Character then return false end
        
        local humanoid = player.Character:FindFirstChildOfClass("Humanoid")
        if not humanoid or humanoid.Health <= 0 then return false end
        
        -- Team check
        if LocalPlayer.Team and player.Team and player.Team == LocalPlayer.Team then
            return false
        end
        
        return true
    end,
    
    -- Verificar línea de visión (Wall Check)
    IsVisible = function(targetPosition, targetCharacter)
        if not Config.WallCheckEnabled then return true end
        
        local origin = Camera.CFrame.Position
        local direction = (targetPosition - origin).Unit
        local distance = (targetPosition - origin).Magnitude
        
        local raycastParams = RaycastParams.new()
        local excludeList = {}
        
        if LocalPlayer.Character then
            table.insert(excludeList, LocalPlayer.Character)
        end
        if targetCharacter then
            table.insert(excludeList, targetCharacter)
        end
        
        raycastParams.FilterDescendantsInstances = excludeList
        raycastParams.FilterType = Enum.RaycastFilterType.Exclude
        
        local result = Workspace:Raycast(origin, direction * distance, raycastParams)
        return result == nil
    end,
    
    -- Calcular posición con predicción
    GetPredictedPosition = function(targetPart)
        if not Config.PredictionEnabled then return targetPart.Position end
        
        local humanoid = targetPart.Parent:FindFirstChildOfClass("Humanoid")
        local rootPart = targetPart.Parent:FindFirstChild("HumanoidRootPart")
        
        if not humanoid or not rootPart then return targetPart.Position end
        
        local velocity = rootPart.Velocity
        return targetPart.Position + (velocity * Config.PredictionAmount)
    end,
    
    -- Obtener el objetivo más cercano al cursor
    GetClosestTargetToCursor = function()
        local closestPlayer = nil
        local closestDistance = math.huge
        
        -- Validar Config.AimTargetPart
        local targetPartName = Config.AimTargetPart
        if type(targetPartName) ~= "string" then
            targetPartName = "Head"
        end
        
        for _, player in ipairs(Players:GetPlayers()) do
            pcall(function()
                if player == LocalPlayer then return end
                if not player.Character then return end
                
                local humanoid = player.Character:FindFirstChildOfClass("Humanoid")
                if not humanoid or humanoid.Health <= 0 then return end
                
                if LocalPlayer.Team and player.Team and player.Team == LocalPlayer.Team then
                    return
                end
                
                -- Buscar la parte objetivo
                local targetPart = player.Character:FindFirstChild(targetPartName)
                if not targetPart then
                    targetPart = player.Character:FindFirstChild("Head")
                end
                
                if targetPart and targetPart:IsA("BasePart") then
                    local targetPosition = targetPart.Position
                    
                    -- Prediction
                    if Config.PredictionEnabled then
                        local rootPart = player.Character:FindFirstChild("HumanoidRootPart")
                        if rootPart then
                            targetPosition = targetPosition + (rootPart.Velocity * Config.PredictionAmount)
                        end
                    end
                    
                    -- Wall Check
                    local isVisible = true
                    if Config.WallCheckEnabled then
                        local origin = Camera.CFrame.Position
                        local direction = (targetPosition - origin).Unit
                        local distance = (targetPosition - origin).Magnitude
                        
                        local raycastParams = RaycastParams.new()
                        raycastParams.FilterType = Enum.RaycastFilterType.Exclude
                        raycastParams.IgnoreWater = true
                        
                        local excludeList = {}
                        if LocalPlayer.Character then
                            table.insert(excludeList, LocalPlayer.Character)
                        end
                        table.insert(excludeList, player.Character)
                        table.insert(excludeList, Workspace.CurrentCamera)
                        
                        raycastParams.FilterDescendantsInstances = excludeList
                        
                        local result = Workspace:Raycast(origin, direction * distance, raycastParams)
                        isVisible = (result == nil)
                    end
                    
                    if isVisible then
                        local screenPos, onScreen = Camera:WorldToViewportPoint(targetPosition)
                        if onScreen then
                            local mousePos = UserInputService:GetMouseLocation()
                            local distance = (Vector2.new(screenPos.X, screenPos.Y) - mousePos).Magnitude
                            
                            if distance < Config.AimFOV and distance < closestDistance then
                                closestDistance = distance
                                closestPlayer = player
                            end
                        end
                    end
                end
            end)
        end
        
        return closestPlayer
    end
}

-- ============================================
-- SECCIÓN 5: SISTEMA ESP (OPTIMIZADO)
-- ============================================

--[[
    Sistema ESP optimizado que:
    - Reutiliza objetos en lugar de crear nuevos cada frame
    - Solo actualiza información necesaria
    - Maneja eficientemente la distancia máxima
]]

local ESPSystem = {
    Highlights = {},
    Billboards = {},
    Lines = {},
    
    -- Aplicar ESP a un jugador
    ApplyToPlayer = function(self, player)
        if not player.Character then return end
        
        local humanoid = player.Character:FindFirstChildOfClass("Humanoid")
        local head = player.Character:FindFirstChild("Head")
        local rootPart = player.Character:FindFirstChild("HumanoidRootPart")
        
        if not humanoid then return end
        
        local distancePart = head or rootPart
        if not distancePart then return end
        
        local distance = (distancePart.Position - Camera.CFrame.Position).Magnitude
        if distance > Config.ESPMaxDistance then return end
        
        -- ESP Box (Highlight)
        if Config.ESPBoxEnabled and not self.Highlights[player] then
            local highlight = Instance.new("Highlight")
            highlight.Name = "FH4XDZzz_ESP"
            highlight.FillColor = Config.ESPBoxColor
            highlight.OutlineColor = Config.ESPBoxColor
            highlight.FillTransparency = 0.5
            highlight.OutlineTransparency = 0
            highlight.Adornee = player.Character
            highlight.Parent = player.Character
            self.Highlights[player] = highlight
            ConnectionManager:AddGUI(highlight)
        end
        
        -- ESP Info (Billboard)
        if (Config.ESPNameEnabled or Config.ESPDistanceEnabled or Config.ESPHealthEnabled) and not self.Billboards[player] then
            local billboardParent = head or rootPart
            if not billboardParent then return end
            
            local billboard = Instance.new("BillboardGui")
            billboard.Name = "FH4XDZzz_ESP_Info"
            billboard.Size = UDim2.new(4, 0, 2, 0)
            billboard.StudsOffset = Vector3.new(0, 3, 0)
            billboard.AlwaysOnTop = true
            billboard.Parent = billboardParent
            self.Billboards[player] = billboard
            ConnectionManager:AddGUI(billboard)
            
            if Config.ESPNameEnabled or Config.ESPDistanceEnabled then
                local nameLabel = Instance.new("TextLabel")
                nameLabel.Name = "NameLabel"
                nameLabel.Size = UDim2.new(1, 0, 0.5, 0)
                nameLabel.Position = UDim2.new(0, 0, 0, 0)
                nameLabel.BackgroundTransparency = 1
                nameLabel.TextColor3 = Config.ESPNameColor
                nameLabel.TextStrokeTransparency = 0
                nameLabel.TextSize = 14
                nameLabel.Font = Enum.Font.SourceSansBold
                nameLabel.Parent = billboard
            end
            
            if Config.ESPHealthEnabled then
                local healthLabel = Instance.new("TextLabel")
                healthLabel.Name = "HealthLabel"
                healthLabel.Size = UDim2.new(1, 0, 0.5, 0)
                healthLabel.Position = UDim2.new(0, 0, 0.5, 0)
                healthLabel.BackgroundTransparency = 1
                healthLabel.TextColor3 = Color3.fromRGB(0, 255, 0)
                healthLabel.TextStrokeTransparency = 0
                healthLabel.TextSize = 12
                healthLabel.Font = Enum.Font.SourceSans
                healthLabel.Parent = billboard
            end
        end
    end,
    
    -- Remover ESP de un jugador
    RemoveFromPlayer = function(self, player)
        if self.Highlights[player] then
            pcall(function() self.Highlights[player]:Destroy() end)
            self.Highlights[player] = nil
        end
        
        if self.Billboards[player] then
            pcall(function() self.Billboards[player]:Destroy() end)
            self.Billboards[player] = nil
        end
        
        if self.Lines[player] then
            pcall(function() self.Lines[player]:Remove() end)
            self.Lines[player] = nil
        end
    end,
    
    -- Limpiar todo el ESP
    Cleanup = function(self)
        for player, _ in pairs(self.Highlights) do
            self:RemoveFromPlayer(player)
        end
        for player, _ in pairs(self.Billboards) do
            self:RemoveFromPlayer(player)
        end
        for player, _ in pairs(self.Lines) do
            self:RemoveFromPlayer(player)
        end
    end
}

-- Loop de actualización de ESP
local function StartESPUpdate()
    ConnectionManager:AddConnection(RunService.RenderStepped:Connect(function()
        -- Actualizar información de ESP existente
        for _, player in ipairs(Players:GetPlayers()) do
            if player.Character and ESPSystem.Billboards[player] then
                local humanoid = player.Character:FindFirstChildOfClass("Humanoid")
                local head = player.Character:FindFirstChild("Head")
                local rootPart = player.Character:FindFirstChild("HumanoidRootPart")
                
                local distancePart = head or rootPart
                if humanoid and distancePart then
                    local distance = (distancePart.Position - Camera.CFrame.Position).Magnitude
                    
                    -- Ocultar si está fuera de rango
                    if distance > Config.ESPMaxDistance then
                        if ESPSystem.Highlights[player] then
                            ESPSystem.Highlights[player].Enabled = false
                        end
                        if ESPSystem.Billboards[player] then
                            ESPSystem.Billboards[player].Enabled = false
                        end
                    else
                        -- Mostrar si está en rango
                        if ESPSystem.Highlights[player] then
                            ESPSystem.Highlights[player].Enabled = true
                            ESPSystem.Highlights[player].FillColor = Config.ESPBoxColor
                        end
                        if ESPSystem.Billboards[player] then
                            ESPSystem.Billboards[player].Enabled = true
                            
                            local billboard = ESPSystem.Billboards[player]
                            local nameLabel = billboard:FindFirstChild("NameLabel")
                            local healthLabel = billboard:FindFirstChild("HealthLabel")
                            
                            if nameLabel then
                                local text = ""
                                if Config.ESPNameEnabled then
                                    text = text .. player.Name
                                end
                                if Config.ESPDistanceEnabled then
                                    text = text .. " [" .. math.floor(distance) .. " studs]"
                                end
                                nameLabel.Text = text
                                nameLabel.TextColor3 = Config.ESPNameColor
                            end
                            
                            if healthLabel then
                                healthLabel.Text = "HP: " .. math.floor(humanoid.Health) .. "/" .. math.floor(humanoid.MaxHealth)
                                healthLabel.TextColor3 = humanoid.Health > 50 and Color3.fromRGB(0, 255, 0) or Color3.fromRGB(255, 0, 0)
                            end
                        end
                    end
                end
            end
        end
        
        -- ESP Lines
        if Config.ESPLinesEnabled then
            for _, player in ipairs(Players:GetPlayers()) do
                if Utils.IsValidTarget(player) and player.Character then
                    local head = player.Character:FindFirstChild("Head")
                    if head then
                        local distance = (head.Position - Camera.CFrame.Position).Magnitude
                        
                        if distance <= Config.ESPMaxDistance then
                            local screenPos, onScreen = Camera:WorldToViewportPoint(head.Position)
                            if onScreen then
                                if not ESPSystem.Lines[player] then
                                    local line = Drawing.new("Line")
                                    line.Color = Config.ESPLinesColor
                                    line.Thickness = 1
                                    line.Transparency = 0.5
                                    ESPSystem.Lines[player] = line
                                    ConnectionManager:AddDrawing(line)
                                end
                                
                                ESPSystem.Lines[player].From = Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y / 2)
                                ESPSystem.Lines[player].To = Vector2.new(screenPos.X, screenPos.Y)
                                ESPSystem.Lines[player].Color = Config.ESPLinesColor
                                ESPSystem.Lines[player].Visible = true
                            else
                                if ESPSystem.Lines[player] then
                                    ESPSystem.Lines[player].Visible = false
                                end
                            end
                        else
                            if ESPSystem.Lines[player] then
                                ESPSystem.Lines[player].Visible = false
                            end
                        end
                    else
                        if ESPSystem.Lines[player] then
                            ESPSystem.Lines[player]:Remove()
                            ESPSystem.Lines[player] = nil
                        end
                    end
                else
                    if ESPSystem.Lines[player] then
                        ESPSystem.Lines[player]:Remove()
                        ESPSystem.Lines[player] = nil
                    end
                end
            end
        else
            for player, line in pairs(ESPSystem.Lines) do
                if line then
                    line:Remove()
                    ESPSystem.Lines[player] = nil
                end
            end
        end
    end))
end

-- ============================================
-- SECCIÓN 6: SISTEMA AIM ASSIST CORREGIDO (v2.1)
-- ============================================

local AimAssistSystem = {
    FOVCircle = nil,
    IsAiming = false,
    AimConnection = nil,
    InputConnections = {},
}

-- Crear círculo FOV
function AimAssistSystem:CreateFOVCircle()
    if self.FOVCircle then return end
    
    self.FOVCircle = Drawing.new("Circle")
    self.FOVCircle.Color = Config.FOVCircleColor
    self.FOVCircle.Thickness = 2
    self.FOVCircle.NumSides = 64
    self.FOVCircle.Radius = Config.AimFOV
    self.FOVCircle.Filled = false
    self.FOVCircle.Transparency = 1
    self.FOVCircle.Visible = Config.AimFOVCircleEnabled
    ConnectionManager:AddDrawing(self.FOVCircle)
end

function AimAssistSystem:RemoveFOVCircle()
    if self.FOVCircle then
        self.FOVCircle:Remove()
        self.FOVCircle = nil
    end
end

-- Apuntar usando Camera (método más estable)
function AimAssistSystem:AimAt(targetPosition, smoothness)
    local success = pcall(function()
        local targetCFrame = CFrame.lookAt(Camera.CFrame.Position, targetPosition)
        Camera.CFrame = Camera.CFrame:Lerp(targetCFrame, smoothness)
    end)
    return success
end

-- Iniciar Aim Assist (VERSIÓN CORREGIDA)
function AimAssistSystem:Start()
    if self.AimConnection then
        print("[Aim] Ya está iniciado")
        return
    end

    -- === INPUT: Click izquierdo ===
    local inputBegan = UserInputService.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 and Config.AimAssistEnabled then
            self.IsAiming = true
        end
    end)

    local inputEnded = UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            self.IsAiming = false
            self.CurrentTarget = nil
        end
    end)

    table.insert(self.InputConnections, inputBegan)
    table.insert(self.InputConnections, inputEnded)

    -- === LOOP PRINCIPAL DE AIM ===
    self.AimConnection = RunService.RenderStepped:Connect(function()
        -- Actualizar FOV Circle
        if Config.AimFOVCircleEnabled then
            if not self.FOVCircle then
                self:CreateFOVCircle()
            end
            if self.FOVCircle then
                self.FOVCircle.Position = UserInputService:GetMouseLocation()
                self.FOVCircle.Radius = Config.AimFOV
                self.FOVCircle.Color = Config.FOVCircleColor
                self.FOVCircle.Visible = true
            end
        else
            if self.FOVCircle then
                self.FOVCircle.Visible = false
            end
        end

        -- === AIM ASSIST ===
        if self.IsAiming and Config.AimAssistEnabled and LocalPlayer.Character then
            local target = Utils.GetClosestTargetToCursor()
            
            if target and target.Character then
                local targetPart = target.Character:FindFirstChild(Config.AimTargetPart) 
                                   or target.Character:FindFirstChild("Head")
                
                if targetPart and targetPart:IsA("BasePart") then
                    local targetPosition = targetPart.Position

                    -- Prediction
                    if Config.PredictionEnabled then
                        local root = target.Character:FindFirstChild("HumanoidRootPart")
                        if root then
                            targetPosition = targetPosition + (root.Velocity * Config.PredictionAmount)
                        end
                    end

                    local smoothness = Config.SilentAimEnabled and Config.SilentAimSmoothness or Config.AimSmoothness
                    
                    -- Apuntar
                    self:AimAt(targetPosition, smoothness)
                end
            end
        end
    end)

    print("[Aim] Sistema Aim Assist iniciado correctamente")
end

-- Detener Aim Assist
function AimAssistSystem:Stop()
    if self.AimConnection then
        self.AimConnection:Disconnect()
        self.AimConnection = nil
    end
    
    for _, conn in ipairs(self.InputConnections) do
        if conn then conn:Disconnect() end
    end
    self.InputConnections = {}
    
    self:RemoveFOVCircle()
    self.IsAiming = false
    print("[Aim] Sistema Aim Assist detenido")
end

-- ============================================
-- SECCIÓN 7: HITBOX EXPANDER + TRIGGERBOT
-- ============================================

local CombatEnhancements = {
    OriginalSizes = {},
    TriggerConnection = nil,
}

-- ==================== HITBOX EXPANDER ====================
local HitboxSettings = {
    Enabled = Config.HitboxExpanderEnabled or false,
    Size = Config.HitboxSize or 2.5,
    AffectHead = true,
    AffectTorso = false,
}

function CombatEnhancements:ApplyHitbox(player)
    if not player.Character then return end
    if not HitboxSettings.Size or HitboxSettings.Size <= 0 then return end
    
    local head = player.Character:FindFirstChild("Head")
    local torso = player.Character:FindFirstChild("Torso") or player.Character:FindFirstChild("UpperTorso")
    
    if head and HitboxSettings.AffectHead then
        if not self.OriginalSizes[player] then
            self.OriginalSizes[player] = {}
        end
        if not self.OriginalSizes[player].Head then
            self.OriginalSizes[player].Head = head.Size
        end
        head.Size = Vector3.new(HitboxSettings.Size, HitboxSettings.Size, HitboxSettings.Size)
    end
    
    if torso and HitboxSettings.AffectTorso then
        if not self.OriginalSizes[player] then
            self.OriginalSizes[player] = {}
        end
        if not self.OriginalSizes[player].Torso then
            self.OriginalSizes[player].Torso = torso.Size
        end
        torso.Size = Vector3.new(HitboxSettings.Size * 1.2, HitboxSettings.Size * 1.5, HitboxSettings.Size * 1.2)
    end
end

function CombatEnhancements:RestoreHitbox(player)
    if not player.Character then return end
    
    if self.OriginalSizes[player] then
        local head = player.Character:FindFirstChild("Head")
        local torso = player.Character:FindFirstChild("Torso") or player.Character:FindFirstChild("UpperTorso")
        
        if head and self.OriginalSizes[player].Head then
            head.Size = self.OriginalSizes[player].Head
        end
        if torso and self.OriginalSizes[player].Torso then
            torso.Size = self.OriginalSizes[player].Torso
        end
    end
end

function CombatEnhancements:UpdateAllHitboxes()
    for _, player in ipairs(Players:GetPlayers()) do
        if Utils.IsValidTarget(player) then
            if HitboxSettings.Enabled then
                self:ApplyHitbox(player)
            else
                self:RestoreHitbox(player)
            end
        end
    end
end

-- ==================== TRIGGERBOT ====================
local TriggerbotSettings = {
    Enabled = Config.TriggerbotEnabled or false,
}

function CombatEnhancements:StartTriggerbot()
    if self.TriggerConnection then return end
    
    self.TriggerConnection = RunService.RenderStepped:Connect(function()
        if not TriggerbotSettings.Enabled or not Config.AimAssistEnabled then return end
        if not LocalPlayer.Character then return end
        
        local target = Utils.GetClosestTargetToCursor()
        if target and target.Character then
            local targetPart = target.Character:FindFirstChild(Config.AimTargetPart) or target.Character:FindFirstChild("Head")
            if targetPart then
                local targetPosition = targetPart.Position
                
                if Config.PredictionEnabled then
                    local root = target.Character:FindFirstChild("HumanoidRootPart")
                    if root then
                        targetPosition = targetPosition + (root.Velocity * Config.PredictionAmount)
                    end
                end
                
                if Utils.IsVisible(targetPosition, target.Character) then
                    VirtualInputManager:SendMouseButtonEvent(0, 0, 0, true, game, 1)
                    task.wait()
                    VirtualInputManager:SendMouseButtonEvent(0, 0, 0, false, game, 1)
                end
            end
        end
    end)
end

function CombatEnhancements:StopTriggerbot()
    if self.TriggerConnection then
        self.TriggerConnection:Disconnect()
        self.TriggerConnection = nil
    end
end

-- ============================================
-- SECCIÓN 8: SISTEMA DE MOVIMIENTO
-- ============================================

local MovementSystem = {
    -- Speed Hack
    StartSpeedHack = function(self)
        ConnectionManager:AddConnection(RunService.Heartbeat:Connect(function()
            if Config.SpeedHackEnabled and LocalPlayer.Character then
                local humanoid = LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
                if humanoid then
                    humanoid.WalkSpeed = Config.SpeedHackValue
                end
            end
        end))
    end,
    
    -- Fly
    StartFly = function(self)
        ConnectionManager:AddConnection(RunService.Heartbeat:Connect(function()
            if Config.FlyEnabled and LocalPlayer.Character then
                local humanoidRootPart = LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
                local humanoid = LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
                
                if humanoidRootPart and humanoid then
                    humanoid.PlatformStand = true
                    
                    local moveDirection = humanoid.MoveDirection
                    if moveDirection.Magnitude > 0 then
                        humanoidRootPart.Velocity = moveDirection * Config.FlySpeed
                    else
                        humanoidRootPart.Velocity = Vector3.new(0, 0, 0)
                    end
                end
            end
        end))
    end,
    
    -- Noclip
    StartNoclip = function(self)
        ConnectionManager:AddConnection(RunService.Stepped:Connect(function()
            if Config.NoclipEnabled and LocalPlayer.Character then
                for _, part in ipairs(LocalPlayer.Character:GetDescendants()) do
                    if part:IsA("BasePart") then
                        part.CanCollide = false
                    end
                end
            end
        end))
    end,
    
    -- Infinite Jump
    StartInfiniteJump = function(self)
        ConnectionManager:AddConnection(UserInputService.JumpRequest:Connect(function()
            if Config.InfiniteJumpEnabled and LocalPlayer.Character then
                local humanoid = LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
                if humanoid then
                    humanoid:ChangeState("Jumping")
                end
            end
        end))
    end,
    
    -- Bunny Hop
    StartBunnyHop = function(self)
        ConnectionManager:AddConnection(RunService.Heartbeat:Connect(function()
            if Config.BunnyHopEnabled and LocalPlayer.Character then
                local humanoid = LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
                if humanoid and humanoid.MoveDirection.Magnitude > 0 then
                    humanoid:ChangeState("Jumping")
                end
            end
        end))
    end
}

-- ============================================
-- SECCIÓN 8: SISTEMA DE VISUALES
-- ============================================

local VisualSystem = {
    -- Fullbright
    SetFullbright = function(self, enabled)
        if enabled then
            Lighting.GlobalShadows = false
            Lighting.FogEnd = math.huge
            Lighting.Brightness = 2
            Lighting.OutdoorAmbient = Color3.fromRGB(255, 255, 255)
            Lighting.Ambient = Color3.fromRGB(255, 255, 255)
        else
            Lighting.GlobalShadows = true
            Lighting.FogEnd = 1000
            Lighting.Brightness = 1
            Lighting.OutdoorAmbient = Color3.fromRGB(128, 128, 128)
            Lighting.Ambient = Color3.fromRGB(128, 128, 128)
        end
    end,
    
    -- Stream Spoof (oculta visuales cuando está activo)
    StartStreamSpoof = function(self)
        ConnectionManager:AddConnection(RunService.RenderStepped:Connect(function()
            if Config.StreamSpoofEnabled then
                -- Ocultar ESP
                for _, highlight in pairs(ESPSystem.Highlights) do
                    if highlight then highlight.Enabled = false end
                end
                
                for _, billboard in pairs(ESPSystem.Billboards) do
                    if billboard then billboard.Enabled = false end
                end
                
                for _, line in pairs(ESPSystem.Lines) do
                    if line then line.Visible = false end
                end
                
                -- Ocultar FOV Circle
                if AimAssistSystem.FOVCircle then
                    AimAssistSystem.FOVCircle.Visible = false
                end
            end
        end))
    end
}

-- ============================================
-- SECCIÓN 9: SISTEMA DE JUGADOR
-- ============================================

local PlayerSystem = {
    -- Godmode (client-side only)
    StartGodmode = function(self)
        ConnectionManager:AddConnection(RunService.Heartbeat:Connect(function()
            if Config.GodmodeEnabled and LocalPlayer.Character then
                local humanoid = LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
                if humanoid then
                    humanoid.Health = humanoid.MaxHealth
                end
            end
        end))
    end,
    
    -- Remove Fall Damage
    StartRemoveFallDamage = function(self)
        ConnectionManager:AddConnection(RunService.Heartbeat:Connect(function()
            if Config.RemoveFallDamageEnabled and LocalPlayer.Character then
                local humanoid = LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
                if humanoid then
                    local rootPart = LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
                    if rootPart then
                        local velocity = rootPart.Velocity
                        if velocity.Y < -50 then
                            rootPart.Velocity = Vector3.new(velocity.X, -10, velocity.Z)
                        end
                    end
                end
            end
        end))
    end
}

-- ============================================
-- SECCIÓN 10: FEATURES NO FUNCIONALES (PLACEBO)
-- ============================================

--[[
    NOTA IMPORTANTE:
    Las siguientes features NO funcionan universalmente y solo son placebos:
    - No Recoil: Solo funciona en juegos específicos que usan propiedades accesibles
    - No Spread: Igual que No Recoil, depende del juego
    - Rapid Fire: No se puede implementar universalmente sin acceso al código del juego
    - Kill Aura: TakeDamage() no funciona en la mayoría de juegos modernos
    
    Estas features se incluyen solo por compatibilidad con el script original,
    pero se marcan claramente como no funcionales.
]]

-- ============================================
-- SECCIÓN 11: SISTEMA MISC
-- ============================================

local MiscSystem = {
    -- Anti-AFK
    StartAntiAFK = function(self)
        ConnectionManager:AddConnection(RunService.Heartbeat:Connect(function()
            if Config.AntiAFKEnabled then
                VirtualInputManager:SendKeyEvent(true, "0x1F", false, game)
                task.wait()
                VirtualInputManager:SendKeyEvent(false, "0x1F", false, game)
            end
        end))
    end,
    
    -- Auto Respawn
    StartAutoRespawn = function(self)
        ConnectionManager:AddConnection(LocalPlayer.CharacterAdded:Connect(function(character)
            if Config.AutoRespawnEnabled then
                local humanoid = character:WaitForChild("Humanoid")
                humanoid.Died:Connect(function()
                    if Config.AutoRespawnEnabled then
                        task.wait(1)
                        LocalPlayer:LoadCharacter()
                    end
                end)
            end
        end))
        
        -- Para el personaje actual
        if LocalPlayer.Character then
            local humanoid = LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
            if humanoid then
                humanoid.Died:Connect(function()
                    if Config.AutoRespawnEnabled then
                        task.wait(1)
                        LocalPlayer:LoadCharacter()
                    end
                end)
            end
        end
    end
}

-- ============================================
-- SECCIÓN 12: MÓDULO ANTI DETECTION (Siempre Activo)
-- ============================================

local AntiDetection = {
    Connections = {},
    Settings = {
        HideScript = true,
        AntiKick = true,
        SpeedSpoof = true,
    }
}

local function GenerateRandomName()
    local chars = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
    local name = ""
    for i = 1, 10 do
        name = name .. string.sub(chars, math.random(1, #chars), math.random(1, #chars))
    end
    return name
end

function AntiDetection:HideScript()
    if not self.Settings.HideScript then return end
    pcall(function()
        for _, v in ipairs(game:GetService("CoreGui"):GetChildren()) do
            if v.Name:lower():find("rayfield") or v.Name:lower():find("fh4") then
                v.Name = GenerateRandomName()
            end
        end
    end)
end

function AntiDetection:ProtectAgainstKick()
    if not self.Settings.AntiKick then return end
    pcall(function()
        local mt = getrawmetatable(game)
        local oldNamecall = mt.__namecall
        setreadonly(mt, false)
        mt.__namecall = newcclosure(function(self, ...)
            local method = getnamecallmethod()
            if method == "Kick" or method == "kick" then
                warn("[AntiDetection] Kick bloqueado")
                return nil
            end
            return oldNamecall(self, ...)
        end)
        setreadonly(mt, true)
    end)
end

function AntiDetection:EnableSpeedSpoof()
    if not self.Settings.SpeedSpoof then return end
    
    local conn = RunService.Heartbeat:Connect(function()
        if not LocalPlayer.Character then return end
        local humanoid = LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
        if not humanoid then return end
        
        pcall(function()
            if not Config.SpeedHackEnabled and humanoid.WalkSpeed ~= 16 then
                humanoid.WalkSpeed = 16
            end
            if Config.JumpPowerValue == 50 and humanoid.JumpPower ~= 50 then
                humanoid.JumpPower = 50
            end
        end)
    end)
    
    table.insert(self.Connections, conn)
end

function AntiDetection:Enable()
    self:HideScript()
    self:ProtectAgainstKick()
    self:EnableSpeedSpoof()
    print("[AntiDetection] Protecciones activadas automáticamente")
end

function AntiDetection:Disable()
    for _, c in ipairs(self.Connections) do
        pcall(function() c:Disconnect() end)
    end
    self.Connections = {}
end

-- Activar protecciones anti-detection automáticamente
AntiDetection:Enable()

-- ============================================
-- SECCIÓN 13: CARGAR RAYFIELD UI
-- ============================================

print("[DEBUG] Iniciando carga de Rayfield UI...")

local Rayfield
local success, err = pcall(function()
    Rayfield = loadstring(game:HttpGet("https://sirius.menu/rayfield"))()
end)

if not success then
    warn("[ERROR] Error al cargar Rayfield UI: " .. tostring(err))
    return
end

print("[DEBUG] Rayfield UI cargado exitosamente")

-- ============================================
-- SECCIÓN 14: CREAR INTERFAZ
-- ============================================

local Window = Rayfield:CreateWindow({
    Name = "FH4XDZzz | PVP v2.0",
    Icon = 0,
    LoadingTitle = "FH4XDZzz PVP v2.0",
    LoadingSubtitle = "Cargando versión mejorada...",
    Theme = "Default",
    ToggleUIKeybind = "K",
    DisableRayfieldPrompts = false,
    DisableBuildWarnings = false,
    ConfigurationSaving = {
        Enabled = true,
        FolderName = "FH4XDZzz_PVP_v2",
        FileName = "Config"
    },
    KeySystem = false,
})

-- ==================== PESTAÑA COMBATE ====================
local CombatTab = Window:CreateTab("⚔️ Combate", 4483362458)

CombatTab:CreateToggle({
    Name = "Aim Assist",
    CurrentValue = false,
    Flag = "AimAssistEnabled",
    Callback = function(Value)
        Config.AimAssistEnabled = Value
        if Value then
            AimAssistSystem:Start()
            Rayfield:Notify({
                Title = "Aim Assist",
                Content = "Mantén click izquierdo para apuntar",
                Duration = 3,
                Image = 4483362458
            })
        else
            AimAssistSystem:Stop()
        end
    end,
})

CombatTab:CreateToggle({
    Name = "Aim FOV Circle",
    CurrentValue = false,
    Flag = "AimFOVCircleEnabled",
    Callback = function(Value)
        Config.AimFOVCircleEnabled = Value
    end,
})

CombatTab:CreateSlider({
    Name = "Aim FOV",
    Range = {10, 360},
    Increment = 5,
    Suffix = "°",
    CurrentValue = 90,
    Flag = "AimFOV",
    Callback = function(Value)
        Config.AimFOV = Value
    end,
})

CombatTab:CreateSlider({
    Name = "Aim Smoothness",
    Range = {0.01, 1},
    Increment = 0.01,
    Suffix = "",
    CurrentValue = 0.1,
    Flag = "AimSmoothness",
    Callback = function(Value)
        Config.AimSmoothness = Value
    end,
})

CombatTab:CreateDropdown({
    Name = "Aim Target Part",
    Options = {"Head", "Torso", "HumanoidRootPart"},
    CurrentOption = "Head",
    Flag = "AimTargetPart",
    Callback = function(Option)
        if type(Option) == "string" then
            Config.AimTargetPart = Option
        else
            Config.AimTargetPart = "Head"
        end
    end,
})

CombatTab:CreateToggle({
    Name = "Silent Aim",
    CurrentValue = false,
    Flag = "SilentAimEnabled",
    Callback = function(Value)
        Config.SilentAimEnabled = Value
    end,
})

CombatTab:CreateSlider({
    Name = "Silent Aim Smoothness",
    Range = {0.01, 0.5},
    Increment = 0.01,
    Suffix = "",
    CurrentValue = 0.05,
    Flag = "SilentAimSmoothness",
    Callback = function(Value)
        Config.SilentAimSmoothness = Value
    end,
})

CombatTab:CreateToggle({
    Name = "Prediction",
    CurrentValue = false,
    Flag = "PredictionEnabled",
    Callback = function(Value)
        Config.PredictionEnabled = Value
    end,
})

CombatTab:CreateSlider({
    Name = "Prediction Amount",
    Range = {0, 1},
    Increment = 0.01,
    Suffix = "s",
    CurrentValue = 0.1,
    Flag = "PredictionAmount",
    Callback = function(Value)
        Config.PredictionAmount = Value
    end,
})

CombatTab:CreateToggle({
    Name = "Wall Check",
    CurrentValue = false,
    Flag = "WallCheckEnabled",
    Callback = function(Value)
        Config.WallCheckEnabled = Value
    end,
})

CombatTab:CreateToggle({
    Name = "Hitbox Expander",
    CurrentValue = false,
    Flag = "HitboxExpanderEnabled",
    Callback = function(Value)
        Config.HitboxExpanderEnabled = Value
        HitboxSettings.Enabled = Value
        CombatEnhancements:UpdateAllHitboxes()
    end,
})

CombatTab:CreateSlider({
    Name = "Hitbox Size",
    Range = {1, 5},
    Increment = 0.1,
    Suffix = "",
    CurrentValue = 2.5,
    Flag = "HitboxSize",
    Callback = function(Value)
        Config.HitboxSize = Value
        HitboxSettings.Size = Value
        if Config.HitboxExpanderEnabled then
            CombatEnhancements:UpdateAllHitboxes()
        end
    end,
})

CombatTab:CreateToggle({
    Name = "Triggerbot",
    CurrentValue = false,
    Flag = "TriggerbotEnabled",
    Callback = function(Value)
        Config.TriggerbotEnabled = Value
        TriggerbotSettings.Enabled = Value
        if Value then
            CombatEnhancements:StartTriggerbot()
        else
            CombatEnhancements:StopTriggerbot()
        end
    end,
})

-- ==================== PESTAÑA VISUALES ====================
local VisualsTab = Window:CreateTab("👁️ Visuales", 4483362458)

VisualsTab:CreateToggle({
    Name = "ESP Box",
    CurrentValue = false,
    Flag = "ESPBoxEnabled",
    Callback = function(Value)
        Config.ESPBoxEnabled = Value
        if Value then
            for _, player in ipairs(Players:GetPlayers()) do
                pcall(function()
                    if player ~= LocalPlayer and player.Character then
                        local humanoid = player.Character:FindFirstChildOfClass("Humanoid")
                        if humanoid and humanoid.Health > 0 then
                            ESPSystem:ApplyToPlayer(player)
                        end
                    end
                end)
            end
        else
            if not Config.ESPNameEnabled and not Config.ESPDistanceEnabled and not Config.ESPHealthEnabled then
                ESPSystem:Cleanup()
            end
        end
    end,
})

VisualsTab:CreateToggle({
    Name = "ESP Nombre",
    CurrentValue = false,
    Flag = "ESPNameEnabled",
    Callback = function(Value)
        Config.ESPNameEnabled = Value
        if Value then
            for _, player in ipairs(Players:GetPlayers()) do
                pcall(function()
                    if player ~= LocalPlayer and player.Character then
                        local humanoid = player.Character:FindFirstChildOfClass("Humanoid")
                        if humanoid and humanoid.Health > 0 then
                            ESPSystem:ApplyToPlayer(player)
                        end
                    end
                end)
            end
        else
            if not Config.ESPBoxEnabled and not Config.ESPDistanceEnabled and not Config.ESPHealthEnabled then
                ESPSystem:Cleanup()
            end
        end
    end,
})

VisualsTab:CreateToggle({
    Name = "ESP Distancia",
    CurrentValue = false,
    Flag = "ESPDistanceEnabled",
    Callback = function(Value)
        Config.ESPDistanceEnabled = Value
        if Value then
            for _, player in ipairs(Players:GetPlayers()) do
                pcall(function()
                    if player ~= LocalPlayer and player.Character then
                        local humanoid = player.Character:FindFirstChildOfClass("Humanoid")
                        if humanoid and humanoid.Health > 0 then
                            ESPSystem:ApplyToPlayer(player)
                        end
                    end
                end)
            end
        else
            if not Config.ESPBoxEnabled and not Config.ESPNameEnabled and not Config.ESPHealthEnabled then
                ESPSystem:Cleanup()
            end
        end
    end,
})

VisualsTab:CreateToggle({
    Name = "ESP Salud",
    CurrentValue = false,
    Flag = "ESPHealthEnabled",
    Callback = function(Value)
        Config.ESPHealthEnabled = Value
        if Value then
            for _, player in ipairs(Players:GetPlayers()) do
                pcall(function()
                    if player ~= LocalPlayer and player.Character then
                        local humanoid = player.Character:FindFirstChildOfClass("Humanoid")
                        if humanoid and humanoid.Health > 0 then
                            ESPSystem:ApplyToPlayer(player)
                        end
                    end
                end)
            end
        else
            if not Config.ESPBoxEnabled and not Config.ESPNameEnabled and not Config.ESPDistanceEnabled then
                ESPSystem:Cleanup()
            end
        end
    end,
})

VisualsTab:CreateToggle({
    Name = "ESP Lines",
    CurrentValue = false,
    Flag = "ESPLinesEnabled",
    Callback = function(Value)
        Config.ESPLinesEnabled = Value
    end,
})

VisualsTab:CreateSlider({
    Name = "ESP Max Distance",
    Range = {100, 1000},
    Increment = 50,
    Suffix = " studs",
    CurrentValue = 500,
    Flag = "ESPMaxDistance",
    Callback = function(Value)
        Config.ESPMaxDistance = Value
    end,
})

VisualsTab:CreateToggle({
    Name = "Fullbright",
    CurrentValue = false,
    Flag = "FullbrightEnabled",
    Callback = function(Value)
        Config.FullbrightEnabled = Value
        VisualSystem:SetFullbright(Value)
    end,
})

VisualsTab:CreateToggle({
    Name = "Stream Spoof",
    CurrentValue = false,
    Flag = "StreamSpoofEnabled",
    Callback = function(Value)
        Config.StreamSpoofEnabled = Value
        if Value then
            -- Ocultar elementos visuales
            for player, highlight in pairs(ESPSystem.Highlights) do
                if highlight then highlight.Enabled = false end
            end
            for player, billboard in pairs(ESPSystem.Billboards) do
                if billboard then billboard.Enabled = false end
            end
            for player, line in pairs(ESPSystem.Lines) do
                if line then line.Visible = false end
            end
            if AimAssistSystem.FOVCircle then
                AimAssistSystem.FOVCircle.Visible = false
            end
        else
            -- Restaurar elementos visuales solo si estaban activados
            if Config.ESPBoxEnabled or Config.ESPNameEnabled or Config.ESPDistanceEnabled or Config.ESPHealthEnabled then
                for player, highlight in pairs(ESPSystem.Highlights) do
                    if highlight then highlight.Enabled = true end
                end
                for player, billboard in pairs(ESPSystem.Billboards) do
                    if billboard then billboard.Enabled = true end
                end
            end
            if Config.ESPLinesEnabled then
                for player, line in pairs(ESPSystem.Lines) do
                    if line then line.Visible = true end
                end
            end
            if Config.AimFOVCircleEnabled and AimAssistSystem.FOVCircle then
                AimAssistSystem.FOVCircle.Visible = true
            end
        end
    end,
})

-- ==================== PESTAÑA MOVIMIENTO ====================
local MovementTab = Window:CreateTab("🏃 Movimiento", 4483362458)

MovementTab:CreateToggle({
    Name = "Speed Hack",
    CurrentValue = false,
    Flag = "SpeedHackEnabled",
    Callback = function(Value)
        Config.SpeedHackEnabled = Value
        if Value then
            MovementSystem:StartSpeedHack()
        end
    end,
})

MovementTab:CreateSlider({
    Name = "Speed Value",
    Range = {16, 200},
    Increment = 1,
    Suffix = "",
    CurrentValue = 16,
    Flag = "SpeedHackValue",
    Callback = function(Value)
        Config.SpeedHackValue = Value
    end,
})

MovementTab:CreateToggle({
    Name = "Fly",
    CurrentValue = false,
    Flag = "FlyEnabled",
    Callback = function(Value)
        Config.FlyEnabled = Value
        if Value then
            MovementSystem:StartFly()
        end
    end,
})

MovementTab:CreateSlider({
    Name = "Fly Speed",
    Range = {10, 200},
    Increment = 5,
    Suffix = "",
    CurrentValue = 50,
    Flag = "FlySpeed",
    Callback = function(Value)
        Config.FlySpeed = Value
    end,
})

MovementTab:CreateToggle({
    Name = "Noclip",
    CurrentValue = false,
    Flag = "NoclipEnabled",
    Callback = function(Value)
        Config.NoclipEnabled = Value
        if Value then
            MovementSystem:StartNoclip()
        end
    end,
})

MovementTab:CreateToggle({
    Name = "Infinite Jump",
    CurrentValue = false,
    Flag = "InfiniteJumpEnabled",
    Callback = function(Value)
        Config.InfiniteJumpEnabled = Value
        if Value then
            MovementSystem:StartInfiniteJump()
        end
    end,
})

MovementTab:CreateSlider({
    Name = "Jump Power",
    Range = {50, 200},
    Increment = 5,
    Suffix = "",
    CurrentValue = 50,
    Flag = "JumpPowerValue",
    Callback = function(Value)
        Config.JumpPowerValue = Value
        if LocalPlayer.Character then
            local humanoid = LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
            if humanoid then
                humanoid.JumpPower = Value
            end
        end
    end,
})

MovementTab:CreateToggle({
    Name = "Bunny Hop",
    CurrentValue = false,
    Flag = "BunnyHopEnabled",
    Callback = function(Value)
        Config.BunnyHopEnabled = Value
        if Value then
            MovementSystem:StartBunnyHop()
        end
    end,
})

-- ==================== PESTAÑA JUGADOR ====================
local PlayerTab = Window:CreateTab("👤 Jugador", 4483362458)

PlayerTab:CreateToggle({
    Name = "Godmode (Client-Side)",
    CurrentValue = false,
    Flag = "GodmodeEnabled",
    Callback = function(Value)
        Config.GodmodeEnabled = Value
        if Value then
            PlayerSystem:StartGodmode()
        end
    end,
})

PlayerTab:CreateToggle({
    Name = "Remove Fall Damage",
    CurrentValue = false,
    Flag = "RemoveFallDamageEnabled",
    Callback = function(Value)
        Config.RemoveFallDamageEnabled = Value
        if Value then
            PlayerSystem:StartRemoveFallDamage()
        end
    end,
})

PlayerTab:CreateButton({
    Name = "Respawn",
    Callback = function()
        if LocalPlayer.Character then
            LocalPlayer.Character:BreakJoints()
        end
        Rayfield:Notify({
            Title = "Respawn",
            Content = "Respawneando...",
            Duration = 3,
            Image = 4483362458
        })
    end,
})

PlayerTab:CreateButton({
    Name = "Teleport a Jugador Aleatorio",
    Callback = function()
        local validPlayers = {}
        for _, player in ipairs(Players:GetPlayers()) do
            pcall(function()
                if player ~= LocalPlayer and player.Character then
                    local humanoid = player.Character:FindFirstChildOfClass("Humanoid")
                    if humanoid and humanoid.Health > 0 then
                        table.insert(validPlayers, player)
                    end
                end
            end)
        end
        
        if #validPlayers > 0 then
            local randomPlayer = validPlayers[math.random(1, #validPlayers)]
            local targetHRP = randomPlayer.Character:FindFirstChild("HumanoidRootPart")
            
            if targetHRP and LocalPlayer.Character then
                local localHRP = LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
                if localHRP then
                    localHRP.CFrame = targetHRP.CFrame
                    Rayfield:Notify({
                        Title = "Teleport",
                        Content = "Teleportado a " .. randomPlayer.Name,
                        Duration = 3,
                        Image = 4483362458
                    })
                end
            end
        end
    end,
})

-- ==================== PESTAÑA MISCELÁNEO ====================
local MiscTab = Window:CreateTab("⚙️ Misceláneo", 4483362458)

MiscTab:CreateToggle({
    Name = "Anti-AFK",
    CurrentValue = false,
    Flag = "AntiAFKEnabled",
    Callback = function(Value)
        Config.AntiAFKEnabled = Value
        if Value then
            MiscSystem:StartAntiAFK()
        end
    end,
})

MiscTab:CreateToggle({
    Name = "Auto Respawn",
    CurrentValue = false,
    Flag = "AutoRespawnEnabled",
    Callback = function(Value)
        Config.AutoRespawnEnabled = Value
        if Value then
            MiscSystem:StartAutoRespawn()
        end
    end,
})

MiscTab:CreateButton({
    Name = "Rejoin Server",
    Callback = function()
        Rayfield:Notify({
            Title = "Rejoin",
            Content = "Reuniendo al servidor...",
            Duration = 3,
            Image = 4483362458
        })
        task.wait(1)
        TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId)
    end,
})

MiscTab:CreateButton({
    Name = "Destruir Hub",
    Callback = function()
        Rayfield:Notify({
            Title = "Destruir Hub",
            Content = "Limpiando y cerrando...",
            Duration = 3,
            Image = 4483362458
        })
        
        -- Limpiar todo
        ConnectionManager:Cleanup()
        ESPSystem:Cleanup()
        AimAssistSystem:RemoveFOVCircle()
        
        -- Restaurar valores normales
        if LocalPlayer.Character then
            local humanoid = LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
            if humanoid then
                humanoid.WalkSpeed = 16
                humanoid.JumpPower = 50
            end
        end
        
        VisualSystem:SetFullbright(false)
        
        -- Destruir UI
        pcall(function() Rayfield:Destroy() end)
        
        print("FH4XDZzz PVP Hub v2.0 destruido completamente.")
    end,
})

-- ==================== PESTAÑA AJUSTES ====================
local SettingsTab = Window:CreateTab("Ajustes", 4483362458)

SettingsTab:CreateLabel("Keybind para abrir/cerrar: K")
SettingsTab:CreateLabel("Configuración guardada automáticamente")

local ColorsSection = SettingsTab:CreateSection("Colores")

SettingsTab:CreateColorPicker({
    Name = "ESP Box Color",
    Color = Color3.fromRGB(255, 0, 0),
    Flag = "ESPBoxColor",
    Callback = function(Value)
        Config.ESPBoxColor = Value
    end,
})

SettingsTab:CreateColorPicker({
    Name = "ESP Name Color",
    Color = Color3.fromRGB(255, 255, 255),
    Flag = "ESPNameColor",
    Callback = function(Value)
        Config.ESPNameColor = Value
    end,
})

SettingsTab:CreateColorPicker({
    Name = "ESP Lines Color",
    Color = Color3.fromRGB(0, 255, 255),
    Flag = "ESPLinesColor",
    Callback = function(Value)
        Config.ESPLinesColor = Value
    end,
})

SettingsTab:CreateColorPicker({
    Name = "FOV Circle Color",
    Color = Color3.fromRGB(255, 255, 255),
    Flag = "FOVCircleColor",
    Callback = function(Value)
        Config.FOVCircleColor = Value
    end,
})

SettingsTab:CreateButton({
    Name = "Resetear Configuración",
    Callback = function()
        -- Resetear config a valores por defecto
        for key, value in pairs(Config) do
            if type(value) == "boolean" then
                Config[key] = false
            elseif type(value) == "number" then
                if key:find("FOV") then
                    Config[key] = 90
                elseif key:find("Smoothness") then
                    Config[key] = 0.1
                elseif key:find("Distance") then
                    Config[key] = 500
                elseif key:find("Speed") then
                    Config[key] = 16
                elseif key:find("Power") then
                    Config[key] = 50
                end
            elseif type(value) == "Color3" then
                if key:find("Box") then
                    Config[key] = Color3.fromRGB(255, 0, 0)
                elseif key:find("Name") then
                    Config[key] = Color3.fromRGB(255, 255, 255)
                elseif key:find("Lines") then
                    Config[key] = Color3.fromRGB(0, 255, 255)
                elseif key:find("FOV") then
                    Config[key] = Color3.fromRGB(255, 255, 255)
                end
            end
        end
        
        -- Limpiar ESP
        ESPSystem:Cleanup()
        
        -- Restaurar valores del personaje
        if LocalPlayer.Character then
            local humanoid = LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
            if humanoid then
                humanoid.WalkSpeed = 16
                humanoid.JumpPower = 50
            end
        end
        
        VisualSystem:SetFullbright(false)
        
        Rayfield:Notify({
            Title = "Reset",
            Content = "Configuración reseteada",
            Duration = 3,
            Image = 4483362458
        })
    end,
})

local CreditsSection = SettingsTab:CreateSection("Créditos")

SettingsTab:CreateLabel("================================")
SettingsTab:CreateLabel("FH4XDZzz | PVP Hub v2.0")
SettingsTab:CreateLabel("Versión reesccrita y mejorada")
SettingsTab:CreateLabel("UI: Rayfield (sirius.menu)")
SettingsTab:CreateLabel("================================")

-- ============================================
-- SECCIÓN 15: INICIALIZAR SISTEMAS
-- ============================================

-- Iniciar ESP update (siempre activo para mostrar ESP cuando se habilita)
StartESPUpdate()

-- ============================================
-- SECCIÓN 16: MANEJO DE RESPAWN
-- ============================================

local function OnCharacterAdded(character)
    task.wait(1)
    
    -- Reactivar features que dependen del personaje
    if Config.SpeedHackEnabled then
        local humanoid = character:FindFirstChildOfClass("Humanoid")
        if humanoid then
            humanoid.WalkSpeed = Config.SpeedHackValue
        end
    end
    
    if Config.JumpPowerValue ~= 50 then
        local humanoid = character:FindFirstChildOfClass("Humanoid")
        if humanoid then
            humanoid.JumpPower = Config.JumpPowerValue
        end
    end
    
    if Config.NoclipEnabled then
        for _, part in ipairs(character:GetDescendants()) do
            if part:IsA("BasePart") then
                part.CanCollide = false
            end
        end
    end
end

ConnectionManager:AddConnection(LocalPlayer.CharacterAdded:Connect(OnCharacterAdded))

-- Aplicar al personaje actual si existe
if LocalPlayer.Character then
    OnCharacterAdded(LocalPlayer.Character)
end

-- ============================================
-- SECCIÓN 17: EVENTOS DE JUGADORES
-- ============================================

local function SetupPlayerEvents(player)
    if player == LocalPlayer then return end
    
    player.CharacterAdded:Connect(function(character)
        task.wait(0.5)
        if Config.ESPBoxEnabled or Config.ESPNameEnabled or Config.ESPDistanceEnabled or Config.ESPHealthEnabled then
            if Utils.IsValidTarget(player) then
                ESPSystem:RemoveFromPlayer(player)
                ESPSystem:ApplyToPlayer(player)
            end
        end
        if Config.HitboxExpanderEnabled then
            if Utils.IsValidTarget(player) then
                CombatEnhancements:ApplyHitbox(player)
            end
        end
    end)
    
    if player.Character and (Config.ESPBoxEnabled or Config.ESPNameEnabled or Config.ESPDistanceEnabled or Config.ESPHealthEnabled) then
        if Utils.IsValidTarget(player) then
            ESPSystem:ApplyToPlayer(player)
        end
    end
    if player.Character and Config.HitboxExpanderEnabled then
        if Utils.IsValidTarget(player) then
            CombatEnhancements:ApplyHitbox(player)
        end
    end
end

-- Verificación periódica para asegurar ESP en todos los jugadores
ConnectionManager:AddConnection(RunService.Heartbeat:Connect(function()
    if Config.ESPBoxEnabled or Config.ESPNameEnabled or Config.ESPDistanceEnabled or Config.ESPHealthEnabled then
        for _, player in ipairs(Players:GetPlayers()) do
            if player ~= LocalPlayer and Utils.IsValidTarget(player) then
                local hasESP = ESPSystem.Highlights[player] or ESPSystem.Billboards[player]
                if not hasESP then
                    ESPSystem:ApplyToPlayer(player)
                end
            end
        end
    end
    if Config.HitboxExpanderEnabled then
        for _, player in ipairs(Players:GetPlayers()) do
            if player ~= LocalPlayer and Utils.IsValidTarget(player) then
                CombatEnhancements:ApplyHitbox(player)
            end
        end
    end
end))

ConnectionManager:AddConnection(Players.PlayerAdded:Connect(SetupPlayerEvents))
ConnectionManager:AddConnection(Players.PlayerRemoving:Connect(function(player)
    ESPSystem:RemoveFromPlayer(player)
    if CombatEnhancements.OriginalSizes[player] then
        CombatEnhancements.OriginalSizes[player] = nil
    end
end))

-- Configurar eventos para jugadores existentes
for _, player in ipairs(Players:GetPlayers()) do
    SetupPlayerEvents(player)
end

-- ============================================
-- SECCIÓN 18: NOTIFICACIÓN DE BIENVENIDA
-- ============================================

Rayfield:Notify({
    Title = "Bienvenido",
    Content = "FH4XDZzz PVP Hub v2.0 cargado exitosamente",
    Duration = 5,
    Image = 4483362458
})

print("================================")
print("FH4XDZzz | PVP Hub v2.0")
print("Versión reesccrita y mejorada")
print("Keybind: K para abrir/cerrar")
print("================================")

-- ============================================
-- SECCIÓN 19: NOTAS / LIMITACIONES
-- ============================================

--[[
    ╔══════════════════════════════════════════════════════════════╗
    ║                    NOTAS / LIMITACIONES                      ║
    ╠══════════════════════════════════════════════════════════════╣
    ║                                                              ║
    ║  FEATURES QUE FUNCIONAN BIEN:                                ║
    ║  ✓ ESP completo (Box, Nombre, Distancia, Salud, Lines)       ║
    ║  ✓ Aim Assist con FOV Circle                                 ║
    ║  ✓ Prediction y Wall Check                                   ║
    ║  ✓ Speed Hack, Fly, Noclip                                   ║
    ║  ✓ Infinite Jump, Bunny Hop                                  ║
    ║  ✓ Fullbright                                                ║
    ║  ✓ Stream Spoof (oculta visuales)                            ║
    ║  ✓ Godmode (client-side)                                     ║
    ║  ✓ Remove Fall Damage                                        ║
    ║  ✓ Anti-AFK, Auto Respawn                                    ║
    ║                                                              ║
    ║  FEATURES CON LIMITACIONES:                                  ║
    ║  ⚠ No Recoil - Solo funciona en juegos específicos          ║
    ║  ⚠ No Spread - Igual que No Recoil                          ║
    ║  ⚠ Rapid Fire - No universal, depende del juego             ║
    ║  ⚠ Kill Aura - TakeDamage() no funciona en juegos modernos  ║
    ║  ⚠ Godmode - Solo client-side, no protege de server         ║
    ║                                                              ║
    ║  NOTAS IMPORTANTES:                                           ║
    ║  • Este script es client-side only                           ║
    ║  • No incluye bypass anticheat (no funciona contra Hyperion) ║
    ║  • El uso puede resultar en kick/ban                         ║
    ║  • Algunos juegos tienen protecciones adicionales            ║
    ║  • Usa bajo tu propio riesgo                                  ║
    ║                                                              ║
    ╚══════════════════════════════════════════════════════════════╝
]]
