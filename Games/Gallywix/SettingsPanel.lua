local ArcadiaNexus = _G.ArcadiaNexus
local A = ArcadiaNexus
local GS = A.GameSettings
local UI = A.UI

local function Build(parent)
    local L = A.GetLocaleTable("GALLYWIX")
    local sounds={}
    for _,item in ipairs(A.GWX_Sounds.catalog) do sounds[#sounds+1]={key=item.key,label=L[item.key]} end
    local section = GS.GuideSection(nil, L, { "guide_1", "guide_2", "guide_3", "guide_6", "guide_4", "guide_save" })
    local guide = { sections = { section } }
    local measured = GS.MeasureGuide(parent, guide.sections, { start = 64 })
    if measured then guide.minHeight = measured end
    GS.Build(parent, {
        settings = A.GWX_Settings, locale = L, layout = "noTheme",
        sound = { items = sounds, columns = 2, masterLabel = L.sound_off,
            masterInverted = true },
        guide = guide,
        extraBoxes = {{title=L.box_rules,height=76,build=function(content,_,settings)
            local cb=A.UI.CreateCheckbox(content,"Gallywix",0,0)
            cb:SetChecked(settings:Get("gallywixEnabled")==true)
            cb:SetScript("OnClick",function(self) settings:Set("gallywixEnabled",self:GetChecked()==true) end)
            cb:SetScript("OnEnter",function(self)
                GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
                GameTooltip:SetText(L.gallywix_tooltip,nil,nil,nil,nil,true)
                GameTooltip:Show()
            end)
            cb:SetScript("OnLeave",function() GameTooltip:Hide() end)
            local function refresh()
                local E=A.GWX_Engine
                local current=E and E.CurrentGallywixEnabled and E:CurrentGallywixEnabled()
                if current==nil then current=settings:Get("gallywixEnabled")==true end
                cb:SetChecked(current)
                if settings:IsConfigLocked() then cb:Disable() else cb:Enable() end
            end
            GS.RegisterRefresh(content,refresh); refresh()
        end},{title=L.box_visuals,height=76,build=function(content,_,settings)
            local cb=A.UI.CreateCheckbox(content,L.lbl_reduced_motion,0,0)
            cb:SetChecked(settings:Get("reducedMotion")==true)
            cb:SetScript("OnClick",function(self) settings:Set("reducedMotion",self:GetChecked()==true) end)
            GS.TrackCheckbox(content,cb,settings,"reducedMotion")
        end}},
    })
    if parent.HookScript and GS.RefreshPanel then parent:HookScript("OnShow",function() GS.RefreshPanel(parent) end) end
end
A.SettingsPanel._builders["GALLYWIX"] = Build
