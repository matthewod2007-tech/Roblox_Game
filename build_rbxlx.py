"""
build_rbxlx.py
Packages the Pixel Drag Racer Luau scripts, Remotes, Lighting, and Drag Strip Workspace
into a ready-to-open Roblox Studio XML place file (PixelDragRacer.rbxlx).
"""

import os
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parent
SRC = ROOT / "src"
OUT_FILE = ROOT / "PixelDragRacer.rbxlx"

_ref_counter = 0


def next_ref() -> str:
    global _ref_counter
    _ref_counter += 1
    return f"RBX{_ref_counter:06X}"


def color3uint8(r: int, g: int, b: int) -> int:
    return (255 << 24) | (r << 16) | (g << 8) | b


def cdata(text: str) -> str:
    # Escape any accidental ']]>' inside source code
    safe = text.replace("]]>", "]]]]><![CDATA[>")
    return f"<![CDATA[{safe}]]>"


def xml_escape(text: str) -> str:
    return (
        text.replace("&", "&amp;")
        .replace("<", "&lt;")
        .replace(">", "&gt;")
        .replace('"', "&quot;")
    )


def part_xml(
    name: str,
    size: tuple[float, float, float],
    pos: tuple[float, float, float],
    rgb: tuple[int, int, int],
    material: int = 272,  # 272=SmoothPlastic, 288=Neon, 816=Concrete, 1088=Metal, 1344=Asphalt
    anchored: bool = True,
    can_collide: bool = True,
    transparency: float = 0.0,
) -> str:
    sx, sy, sz = size
    px, py, pz = pos
    col = color3uint8(*rgb)
    return f"""
      <Item class="Part" referent="{next_ref()}">
        <Properties>
          <string name="Name">{xml_escape(name)}</string>
          <bool name="Anchored">{str(anchored).lower()}</bool>
          <bool name="CanCollide">{str(can_collide).lower()}</bool>
          <Color3uint8 name="Color3uint8">{col}</Color3uint8>
          <token name="Material">{material}</token>
          <float name="Transparency">{transparency}</float>
          <token name="TopSurface">0</token>
          <token name="BottomSurface">0</token>
          <Vector3 name="size">
            <X>{sx}</X>
            <Y>{sy}</Y>
            <Z>{sz}</Z>
          </Vector3>
          <CoordinateFrame name="CFrame">
            <X>{px}</X>
            <Y>{py}</Y>
            <Z>{pz}</Z>
            <R00>1</R00><R01>0</R01><R02>0</R02>
            <R10>0</R10><R11>1</R11><R12>0</R12>
            <R20>0</R20><R21>0</R21><R22>1</R22>
          </CoordinateFrame>
        </Properties>
      </Item>"""


def script_xml(class_name: str, name: str, file_path: Path) -> str:
    source = file_path.read_text(encoding="utf-8")
    return f"""
      <Item class="{class_name}" referent="{next_ref()}">
        <Properties>
          <string name="Name">{xml_escape(name)}</string>
          <ProtectedString name="Source">{cdata(source)}</ProtectedString>
        </Properties>
      </Item>"""


def remote_xml(class_name: str, name: str) -> str:
    return f"""
      <Item class="{class_name}" referent="{next_ref()}">
        <Properties>
          <string name="Name">{xml_escape(name)}</string>
        </Properties>
      </Item>"""


def build():
    # Static 4-lane winter highway base geometry (visible immediately in Roblox Studio Edit Mode!)
    world_parts = [
        # Main 4-lane medium-charcoal highway asphalt
        part_xml("AsphaltTrack", (1900, 1, 42), (770, -0.5, 0), (74, 78, 86), material=816),
        # Subtle horizontal rubberized lane wear strips & shoulder bands
        part_xml("LaneWear1", (1880, 0.04, 5.8), (770, 0.02, -15.2), (64, 68, 76), material=272, can_collide=False),
        part_xml("LaneWear2", (1880, 0.04, 5.8), (770, 0.02, -5.2), (62, 66, 74), material=272, can_collide=False),
        part_xml("LaneWear3", (1880, 0.04, 5.8), (770, 0.02, 5.2), (62, 66, 74), material=272, can_collide=False),
        part_xml("LaneWear4", (1880, 0.04, 5.8), (770, 0.02, 15.2), (64, 68, 76), material=272, can_collide=False),
        part_xml("ShoulderBandNorth", (1880, 0.04, 2.0), (770, 0.02, -19.8), (88, 93, 102), material=272, can_collide=False),
        part_xml("ShoulderBandSouth", (1880, 0.04, 2.0), (770, 0.02, 19.8), (88, 93, 102), material=272, can_collide=False),
        # Crisp solid white outer highway border lines
        part_xml("LaneEdgeNorth", (1800, 0.06, 0.7), (800, 0.04, -20.2), (244, 248, 255), material=272, can_collide=False),
        part_xml("LaneEdgeSouth", (1800, 0.06, 0.7), (800, 0.04, 20.2), (244, 248, 255), material=272, can_collide=False),
        # North (far / top) layered snowbank & steel highway guardrail
        part_xml("SnowShoulderNorth", (1900, 0.45, 4.2), (770, 0.22, -23.1), (234, 241, 250), material=272),
        part_xml("SnowCurbNorth", (1900, 1.0, 1.8), (770, 0.5, -25.5), (200, 213, 232), material=272),
        part_xml("BackGuardrailBase", (1860, 1.5, 1.4), (790, 0.75, -26.8), (168, 180, 196), material=816),
        part_xml("BackGuardrailBeam", (1860, 0.95, 0.45), (790, 1.95, -25.9), (206, 216, 228), material=1088),
        part_xml("BackGuardrailSnowCap", (1860, 0.65, 1.9), (790, 2.65, -26.9), (246, 250, 255), material=272),
        part_xml("SnowBankNorthMid", (1950, 3.2, 11.0), (770, 1.6, -33.0), (238, 244, 252), material=272),
        part_xml("SnowBankNorthShadow", (1950, 4.2, 3.0), (770, 2.1, -39.5), (196, 211, 232), material=272),
        part_xml("GroundNorthSnow", (1950, 4.0, 220), (770, 0.5, -148), (226, 236, 248), material=272),
        # South (near / foreground) layered snowbank & low steel shoulder rail
        part_xml("SnowShoulderSouth", (1900, 0.36, 4.4), (770, 0.18, 23.2), (236, 243, 252), material=272),
        part_xml("FrontGuardrailBeam", (1860, 0.72, 0.4), (790, 1.02, 24.9), (196, 206, 220), material=1088, can_collide=False),
        part_xml("SnowBankSouthFront", (1950, 1.45, 7.6), (770, 0.72, 28.8), (246, 250, 255), material=272),
        part_xml("SnowBankSouthShadow", (1950, 1.8, 3.2), (770, 0.9, 33.8), (200, 214, 234), material=272),
        part_xml("GroundSouthSnow", (1950, 2.0, 90), (770, -0.1, 78), (226, 236, 248), material=272),
        # Start Line Pad & Trackside Christmas Tree
        part_xml("StartLinePad", (2.2, 0.08, 40.4), (0, 0.05, 0), (248, 250, 255), material=272, can_collide=False),
        part_xml("TreePole", (0.65, 11.5, 0.65), (11, 5.75, -22.2), (110, 118, 132), material=1088, can_collide=False),
        part_xml("TreeHead", (1.2, 5.2, 1.8), (11, 9.6, -22.2), (38, 42, 52), material=1088, can_collide=False),
    ]
    for dx in range(-40, 1641, 38):
        for dz in (-10.2, 0.0, 10.2):
            world_parts.append(
                part_xml(f"LaneDash_{dx}_{int(dz)}", (13.5, 0.06, 0.55), (dx, 0.045, dz), (238, 243, 252), material=272, can_collide=False)
            )

    remote_names = [
        "GetPlayerData",
        "BuyUpgrade",
        "EquipUpgrade",
        "BuyCar",
        "SelectCar",
        "UpdateCosmetics",
        "UpdateTuning",
        "SubmitRaceResult",
    ]
    remotes_xml = "".join(remote_xml("RemoteFunction", name) for name in remote_names)

    modules_dir = SRC / "ReplicatedStorage" / "Modules"
    server_dir = SRC / "ServerScriptService"
    client_dir = SRC / "StarterPlayer" / "StarterPlayerScripts"

    modules_xml = (
        script_xml("ModuleScript", "GameConfig", modules_dir / "GameConfig.luau")
        + script_xml("ModuleScript", "CarPhysics", modules_dir / "CarPhysics.luau")
        + script_xml("ModuleScript", "CarBuilder", modules_dir / "CarBuilder.luau")
    )

    server_xml = script_xml("Script", "GameServer", server_dir / "GameServer.luau")

    client_xml = (
        script_xml("ModuleScript", "RaceHUD", client_dir / "RaceHUD.luau")
        + script_xml("ModuleScript", "GarageUI", client_dir / "GarageUI.luau")
        + script_xml("ModuleScript", "SoundController", client_dir / "SoundController.luau")
        + script_xml("LocalScript", "PixelCarClient", client_dir / "PixelCarClient.luau")
    )

    rbxlx = f"""<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">
  <External>null</External>
  <External>nil</External>

  <Item class="Workspace" referent="{next_ref()}">
    <Properties>
      <string name="Name">Workspace</string>
      <float name="Gravity">196.2</float>
    </Properties>
    <Item class="Camera" referent="{next_ref()}">
      <Properties>
        <string name="Name">Camera</string>
        <float name="FieldOfView">32</float>
        <CoordinateFrame name="CFrame">
          <X>14</X><Y>24</Y><Z>56</Z>
          <R00>1</R00><R01>0</R01><R02>0</R02>
          <R10>0</R10><R11>0.915</R11><R12>0.404</R12>
          <R20>0</R20><R21>-0.404</R21><R22>0.915</R22>
        </CoordinateFrame>
      </Properties>
    </Item>
    <Item class="Folder" referent="{next_ref()}">
      <Properties>
        <string name="Name">DragStripBase</string>
      </Properties>{"".join(world_parts)}
    </Item>
  </Item>

  <Item class="Lighting" referent="{next_ref()}">
    <Properties>
      <string name="Name">Lighting</string>
      <float name="ClockTime">11.6</float>
      <float name="Brightness">2.65</float>
      <bool name="GlobalShadows">true</bool>
      <Color3 name="Ambient">
        <R>0.58</R><G>0.62</G><B>0.70</B>
      </Color3>
      <Color3 name="OutdoorAmbient">
        <R>0.72</R><G>0.78</G><B>0.88</B>
      </Color3>
      <Color3 name="ColorShift_Top">
        <R>0.95</R><G>0.97</G><B>1.00</B>
      </Color3>
    </Properties>
    <Item class="Atmosphere" referent="{next_ref()}">
      <Properties>
        <string name="Name">Atmosphere</string>
        <float name="Density">0.20</float>
        <float name="Offset">0.30</float>
        <Color3 name="Color">
          <R>0.86</R><G>0.91</G><B>0.98</B>
        </Color3>
        <Color3 name="Decay">
          <R>0.76</R><G>0.84</G><B>0.94</B>
        </Color3>
      </Properties>
    </Item>
    <Item class="BloomEffect" referent="{next_ref()}">
      <Properties>
        <string name="Name">NeonBloom</string>
        <bool name="Enabled">true</bool>
        <float name="Intensity">0.18</float>
        <float name="Size">16</float>
        <float name="Threshold">1.35</float>
      </Properties>
    </Item>
    <Item class="ColorCorrectionEffect" referent="{next_ref()}">
      <Properties>
        <string name="Name">WinterPop</string>
        <bool name="Enabled">true</bool>
        <float name="Brightness">0.02</float>
        <float name="Contrast">0.10</float>
        <float name="Saturation">0.08</float>
      </Properties>
    </Item>
  </Item>

  <Item class="ReplicatedStorage" referent="{next_ref()}">
    <Properties>
      <string name="Name">ReplicatedStorage</string>
    </Properties>
    <Item class="Folder" referent="{next_ref()}">
      <Properties>
        <string name="Name">Modules</string>
      </Properties>{modules_xml}
    </Item>
    <Item class="Folder" referent="{next_ref()}">
      <Properties>
        <string name="Name">Remotes</string>
      </Properties>{remotes_xml}
    </Item>
  </Item>

  <Item class="ServerScriptService" referent="{next_ref()}">
    <Properties>
      <string name="Name">ServerScriptService</string>
    </Properties>{server_xml}
  </Item>

  <Item class="StarterGui" referent="{next_ref()}">
    <Properties>
      <string name="Name">StarterGui</string>
    </Properties>
  </Item>

  <Item class="StarterPlayer" referent="{next_ref()}">
    <Properties>
      <string name="Name">StarterPlayer</string>
      <float name="CharacterWalkSpeed">0</float>
      <float name="CharacterJumpPower">0</float>
    </Properties>
    <Item class="StarterPlayerScripts" referent="{next_ref()}">
      <Properties>
        <string name="Name">StarterPlayerScripts</string>
      </Properties>{client_xml}
    </Item>
    <Item class="StarterCharacterScripts" referent="{next_ref()}">
      <Properties>
        <string name="Name">StarterCharacterScripts</string>
      </Properties>
    </Item>
  </Item>
</roblox>
"""

    OUT_FILE.write_text(rbxlx, encoding="utf-8")

    # Validate XML structure cleanly!
    tree = ET.parse(OUT_FILE)
    root = tree.getroot()
    items = root.findall(".//Item")
    print(f"Successfully built {OUT_FILE} ({OUT_FILE.stat().st_size:,} bytes, {len(items)} Roblox instances).")


if __name__ == "__main__":
    build()
