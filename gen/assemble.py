"""Сборка StatsCopy без внешних Python-зависимостей."""
from pathlib import Path
import re
import sys
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
OUT = Path(sys.argv[1]).resolve() if len(sys.argv) > 1 else ROOT / 'out/StatsCopy'
sys.path.insert(0, str(ROOT / 'tools'))
import strip_debug

version = re.search(r'SC.VERSION = "([^"]+)"', (ROOT / 'lua/Util.lua').read_text(encoding='utf-8')).group(1)
scripts = [name for name in ('LibDnD', 'Util', 'Engine', 'UI', 'Main') if (ROOT / 'lua' / (name + '.lua')).is_file()]
for folder in ('Scripts', 'Texts', 'Widgets'):
    (OUT / folder).mkdir(parents=True, exist_ok=True)
for name in scripts:
    raw = (ROOT / 'lua' / (name + '.lua')).read_bytes()
    data = raw if name == 'LibDnD' else strip_debug.strip(raw.decode('utf-8'), where=name).encode('cp1251')
    (OUT / 'Scripts' / (name + '.lua')).write_bytes(data)
refs = ''.join(f'<Item href="Scripts/{name}.lua"/>' for name in scripts)
(OUT / 'AddonDesc.(UIAddon).xdb').write_text(f'''<?xml version="1.0" encoding="UTF-8"?>
<UIAddon><Name>StatsCopy</Name><AutoStart>true</AutoStart>
<userAddonInfo><name href="Texts/AddonName.txt"/><description href="Texts/AddonDescription.txt"/><author>NoMercy</author><version>{version}</version></userAddonInfo>
<ScriptFileRefs>{refs}</ScriptFileRefs><Form href="Widgets/MainForm.(WidgetForm).xdb"/></UIAddon>''', encoding='utf-8')
(OUT / 'Widgets/MainForm.(WidgetForm).xdb').write_text('''<?xml version="1.0" encoding="UTF-8"?>
<WidgetForm><Name>StatsCopy</Name><Priority>10000</Priority><Children><Item href="Copy.(WidgetButton).xdb"/></Children>
<Placement><X><Pos>0</Pos><Align>WIDGET_ALIGN_BOTH</Align></X><Y><Pos>0</Pos><Align>WIDGET_ALIGN_BOTH</Align></Y></Placement>
<PickChildrenOnly>true</PickChildrenOnly><Visible>true</Visible></WidgetForm>''', encoding='utf-8')
(OUT / 'Widgets/Copy.(WidgetButton).xdb').write_text('''<?xml version="1.0" encoding="UTF-8"?>
<WidgetButton><Name>Copy</Name><Priority>4000</Priority>
<Header><Prototype href="/Mods/SampleCommon/Button/ButtonRegular.Prototype.(WidgetButton).xdb#xpointer(/WidgetButton)"/></Header>
<Placement><X><Pos>30</Pos><Size>32</Size><Align>WIDGET_ALIGN_LOW</Align></X><Y><Pos>220</Pos><Size>32</Size><Align>WIDGET_ALIGN_LOW</Align></Y></Placement>
<Enabled>true</Enabled><Visible>true</Visible><Variants><Item><PushedOffset x="0" y="0"/><Reaction>COPY_TARGET_STATS</Reaction><ReactionOnUp>true</ReactionOnUp></Item></Variants></WidgetButton>''', encoding='utf-8')
for name, text in {'AddonName': f'StatsCopy v{version}', 'AddonDescription': 'Копирует расстановку характеристик экипировки цели по слотам с помощью инсигний.'}.items():
    (OUT / 'Texts' / (name + '.txt')).write_bytes(b'\xff\xfe' + text.encode('utf-16-le'))
for path in OUT.rglob('*.xdb'):
    for element in ET.parse(path).iter():
        ref = element.get('href', '')
        if ref and not ref.startswith('/'):
            assert (path.parent / ref.split('#')[0]).is_file(), (path, ref)
(OUT / 'addon-manifest.json').write_bytes((ROOT / 'addon-manifest.json').read_bytes())
print(f'StatsCopy {version}: {OUT}')
