--!strict
-- ServerModeConfig.luau
-- Configuração central dos modos de servidor (Public Arena vs Training Mode isolado de 1 jogador).
--
-- COMO CONFIGURAR MAPAS/PLACES SEPARADOS NO ROBLOX STUDIO:
-- 1) Publique o jogo na Roblox e abra: View -> Asset Manager -> Places.
-- 2) Clique com o botão direito em Places -> "Add New Place", renomeie para "Training Grounds"
--    e ajuste o Max Players dessa Place para 1.
-- 3) Clique com o botão direito nas Places no Asset Manager -> "Copy ID to Clipboard" e cole abaixo:
--      • PublicPlaceId   = ID da Place principal pública (Start Place)
--      • TrainingPlaceId = ID da Place de Treinamento
-- OBS: Mesmo enquanto TrainingPlaceId estiver 0, o sistema já cria automaticamente um ReservedServer
--      privado isolado (1 jogador) usando o próprio game.PlaceId via TeleportService!

export type ServerMode = "Public" | "Training"

local ServerModeConfig = {
	-- Cole os PlaceIds reais aqui quando criar a Place separada no Asset Manager -> Places (0 = usa o PlaceId atual)
	PublicPlaceId = 0,
	TrainingPlaceId = 0,

	-- Modo inicial ao dar Play no Roblox Studio ("Public" por padrão; o botão no menu alterna ao vivo no Studio!)
	StudioDefaultMode = "Public" :: ServerMode,

	-- Limite estrito de jogadores no servidor de Treinamento
	TrainingMaxPlayers = 1,
}

function ServerModeConfig.IsTrainingMode(workspace: Workspace): boolean
	return workspace:GetAttribute("ServerMode") == "Training"
end

function ServerModeConfig.GetMode(workspace: Workspace): ServerMode
	return if workspace:GetAttribute("ServerMode") == "Training" then "Training" else "Public"
end

return ServerModeConfig
