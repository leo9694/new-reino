# Etapa 15C — Ambientes submersos e ecótonos

## Auditoria inicial

Base de trabalho `252fbf2`. A versão de dois biomas usava calor e umidade contínuos para calcular aridez, com interpolação suave e seleção probabilística da flora. Na expansão regional, relevo e clima já recebiam médias do atlas, mas o lote de terreno usava a textura de uma única região e o espalhador escolhia o vencedor no ponto. A fronteira podia trocar várias decisões no mesmo lugar.

O ambiente submerso já consultava a geometria de rios, lagos e mar para ativar a câmera. O nevoeiro era idêntico em toda água. A flora aquática genética existia no catálogo, porém a projeção de representantes excluía células inundadas. A etapa usa o atlas, a superfície hidráulica, o substrato e as coortes existentes como donos dos dados.

O balanço volumétrico entre todos os sistemas, a recuperação da diversidade em redes conectadas e o orçamento dos piores quadros seguem como critérios de aprovação. [Referência da etapa 15B](PHASE_15B.md)
