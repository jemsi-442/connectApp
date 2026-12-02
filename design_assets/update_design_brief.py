from io import BytesIO
from pathlib import Path
from pypdf import PdfReader, PdfWriter
from reportlab.pdfgen import canvas
from reportlab.lib.colors import white, HexColor
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.lib.pagesizes import A4
from reportlab.platypus import Paragraph
from reportlab.lib.styles import ParagraphStyle

path=Path('/home/jaykali/connectApp/JAYTRIX-Connect-Design-Brief.pdf')
reader=PdfReader(str(path))
W,H=A4
pdfmetrics.registerFont(TTFont('DVM','/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'))
pdfmetrics.registerFont(TTFont('DVMB','/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'))
navy=HexColor('#071B39'); blue=HexColor('#1478F2'); muted=HexColor('#718096'); pale=HexColor('#F3F7FC'); line=HexColor('#DFE7F0')

def make_page(draw):
    buf=BytesIO(); c=canvas.Canvas(buf,pagesize=A4)
    c.setFillColor(white); c.rect(0,0,W,H,fill=1,stroke=0)
    draw(c); c.save(); buf.seek(0)
    return PdfReader(buf).pages[0]

def text(c,s,x,top,size,color=navy,bold=False):
    c.setFont('DVMB' if bold else 'DVM',size); c.setFillColor(color); c.drawString(x,H-top-size,s)
def para(c,s,x,top,w,size=8,color=navy,leading=None,bold=False):
    st=ParagraphStyle('brief',fontName='DVMB' if bold else 'DVM',fontSize=size,leading=leading or size*1.4,textColor=color)
    p=Paragraph(s,st); _,h=p.wrap(w,400); p.drawOn(c,x,H-top-h)
def header(c,section,title,subtitle):
    c.setFillColor(blue); c.roundRect(42,H-59,5,22,2,fill=1,stroke=0)
    text(c,section,58,39,8,blue,True); text(c,title,42,72,23,navy,True); text(c,subtitle,42,109,9,muted)
def footer(c,n,label='DESIGN BRIEF'):
    c.setStrokeColor(line); c.line(42,35,553,35)
    text(c,f'JAYTRIX SYSTEMS  •  {label}  •  OCTOBER 2026',42,816,7,muted)
    c.setFont('DVM',7); c.setFillColor(muted); c.drawRightString(553,18,f'{n:02d}')

def page_cover(c):
    c.setFillColor(navy); c.rect(0,0,W,H,fill=1,stroke=0)
    c.setFillColor(HexColor('#0D3978')); c.circle(W+10,H-10,170,fill=1,stroke=0)
    c.setFillColor(blue); c.circle(W+4,H+4,96,fill=1,stroke=0)
    text(c,'JAYTRIX SYSTEMS  /  PRODUCT DESIGN',42,50,8,HexColor('#54B8FF'),True)
    text(c,'JAYTRIX',42,174,17,HexColor('#C6D9F2'),True)
    text(c,'Connect',42,203,36,white,True)
    para(c,'Design Brief',42,264,430,22,white,leading=29,bold=True)
    para(c,'People, services and opportunities in one place.',42,311,450,11,HexColor('#D8E7F7'),leading=16)
    para(c,'Images are visual references; locations and content shown are examples only.',42,403,430,8,HexColor('#BFD2E8'),leading=12)
    text(c,'DRAFT  •  VERSION 1',42,788,7,HexColor('#A8C4E4'),True)

def page_visual(c):
    header(c,'02 / VISUAL LANGUAGE','Color, type and components','Use the logo as the identity source while keeping content areas calm and easy to scan.')
    colors=[('Brand navy','#082B61 • Headings, headers and key brand areas','#082B61'),('Action blue','#1478F2 • Primary buttons, links and active states','#1478F2'),('Charcoal','#202936 • Body copy and secondary icons','#202936'),('White','#FFFFFF • Cards and content surfaces','#FFFFFF'),('Background','#F3F7FC • Page backgrounds and list areas','#F3F7FC'),('Status teal','#159E91 • Positive states such as “Available”','#159E91')]
    for i,(name,desc,hexv) in enumerate(colors):
        col=i%2; row=i//2; x=42+col*266; y=162+row*88
        c.setFillColor(white); c.setStrokeColor(line); c.setLineWidth(.8); c.roundRect(x,H-y-70,245,70,10,fill=1,stroke=1)
        c.setFillColor(HexColor(hexv)); c.roundRect(x+14,H-y-49,28,28,7,fill=1,stroke=0)
        text(c,name,x+53,y+12,9,navy,True); para(c,desc,x+53,y+31,177,7,muted,9)
    text(c,'UI ACTIONS',42,444,8,blue,True)
    for i,(label,fill,stroke,color) in enumerate([('Primary action',blue,blue,white),('Secondary action',white,line,navy),('Filter / tab',HexColor('#EAF4FF'),HexColor('#C9DEF5'),blue)]):
        x=42+i*174; c.setFillColor(fill); c.setStrokeColor(stroke); c.roundRect(x,H-479-37,159,37,10,fill=1,stroke=1); c.setFont('DVMB',7); c.setFillColor(color); c.drawCentredString(x+79.5,H-479-23,label)
    para(c,'Use a clear sans-serif typeface. Use bold weights for headings and buttons, and regular weight for supporting text. Cards should have soft corners, generous spacing and strong photography.',42,535,511,8,navy,leading=12)
    c.setFillColor(HexColor('#EAF4FF')); c.roundRect(42,H-625-106,511,106,12,fill=1,stroke=0)
    text(c,'ACCESSIBILITY PRINCIPLE',58,643,8,blue,True)
    para(c,'Keep text legible over photography. Communicate states through color and a label or icon. Make tap targets comfortable to use, and preserve readable contrast across the interface.',58,665,477,8,navy,leading=13)
    footer(c,3)

def page_product(c):
    header(c,'01 / PRODUCT CONCEPT','What is JAYTRIX Connect?','One simple way to discover services, property, food and people.')
    para(c,'JAYTRIX Connect brings everyday needs together across markets. The app interface will use English. Location is detected with the user’s permission when needed; search results can also be changed by choosing another area.',42,151,511,9,navy,leading=14)
    items=[
      ('01','Assets','Homes, rooms, land and vehicles; results match the selected market and area.'),
      ('02','Food','Restaurants, menus and orders where delivery is available.'),
      ('03','Services','Find providers who serve the detected or selected area.'),
      ('04','Connect','Discover people and profiles; manage conversations and personal safety.')]
    for i,(num,title,body) in enumerate(items):
        col=i%2; row=i//2; x=42+col*266; y=226+row*126
        c.setFillColor(white); c.setStrokeColor(line); c.setLineWidth(.8); c.roundRect(x,H-y-107,245,107,12,fill=1,stroke=1)
        c.setFillColor(HexColor('#EAF4FF')); c.circle(x+26,H-y-29,13,fill=1,stroke=0)
        c.setFont('DVMB',7); c.setFillColor(blue); c.drawCentredString(x+26,H-y-32,num)
        text(c,title,x+48,y+17,11,navy,True); para(c,body,x+16,y+47,213,8,muted,leading=12)
    c.setFillColor(HexColor('#EAF4FF')); c.roundRect(42,H-512-96,511,96,12,fill=1,stroke=0)
    text(c,'PRODUCT PRINCIPLES',58,529,8,blue,True)
    para(c,'English-only interface. TZS for Tanzania. Location is detected with permission and can be changed; currencies for additional markets will be added as supported services expand.',58,550,476,8,navy,leading=13)
    footer(c,2)

def page_flow(c):
    header(c,'03 / SCREEN FLOW','User journey','From app introduction to discovery, action and account settings.')
    items=[
      ('01','Splash & Welcome','Official logo, product value, get started or log in.'),
      ('02','Account','Sign up or log in with email or phone; the interface is in English.'),
      ('03','Home & location','Detect location with permission when nearby services are needed; allow manual changes.'),
      ('04','Discovery','Assets, Food, Services and Connect from one Home screen.'),
      ('05','Details & action','Compare information, contact a person, send a request or place an order.'),
      ('06','Profile & settings','Manage account, listings, location, currency and privacy.')]
    for i,(num,title,body) in enumerate(items):
        col=i%2; row=i//2; x=42+col*266; y=164+row*124
        c.setFillColor(white); c.setStrokeColor(line); c.setLineWidth(.8); c.roundRect(x,H-y-105,245,105,12,fill=1,stroke=1)
        c.setFillColor(blue if i==0 else HexColor('#BFD8F6')); c.circle(x+24,H-y-27,11,fill=1,stroke=0)
        c.setFont('DVMB',6.5); c.setFillColor(white if i==0 else navy); c.drawCentredString(x+24,H-y-29.5,num)
        text(c,title,x+44,y+16,9.5,navy,True); para(c,body,x+16,y+45,213,7.5,muted,leading=11)
    c.setFillColor(HexColor('#EAF4FF')); c.roundRect(42,H-566-90,511,90,12,fill=1,stroke=0)
    text(c,'BOTTOM NAVIGATION',58,582,8,blue,True)
    text(c,'Home     Assets     Food     Services     Connect     Profile',58,608,8,navy,True)
    para(c,'Ask for location only when a feature needs it; allow people to change their area without adding a language-selection step.',58,630,476,7.5,muted,leading=11)
    footer(c,4)

def page_steps(c):
    header(c,'04 / IMPLEMENTATION STEPS','From brief to prototype','A practical sequence for building and reviewing the JAYTRIX Connect experience.')
    steps=[
      ('STEP 1','Confirm scope','Choose the first-release features; English interface, detected location and TZS in Tanzania.'),
      ('STEP 2','Wireframes','Plan Home and one key journey for every included feature area.'),
      ('STEP 3','Branded UI','Apply the brand colors, components, photography and screen states.'),
      ('STEP 4','Prototype','Connect screens to demonstrate a user journey from Home to a completed action.'),
      ('STEP 5','Refinement','Review mobile use; refine copy and empty, loading and error states.')]
    for i,(label,title,body) in enumerate(steps):
        y=151+i*82
        c.setFillColor(white); c.setStrokeColor(line); c.setLineWidth(.8); c.roundRect(86,H-y-68,467,68,12,fill=1,stroke=1)
        c.setFillColor(blue if i==0 else HexColor('#BFD8F6')); c.circle(61,H-y-34,10,fill=1,stroke=0)
        text(c,label,101,y+10,6.5,blue,True); text(c,title,101,y+27,11,navy,True); para(c,body,252,y+22,282,8,muted,leading=11)
    card_y=594
    c.setFillColor(HexColor('#EAF4FF')); c.roundRect(42,H-card_y-103,511,103,12,fill=1,stroke=0)
    text(c,'DECISIONS TO CONFIRM',58,card_y+15,8,blue,True)
    para(c,'• Should the first release include all four areas: Assets, Food, Services and Connect? &nbsp; • Which market should pilot first? &nbsp; • Which payment methods are required?',58,card_y+36,475,8,navy,leading=13)
    para(c,'Current direction: English-only app interface. Use TZS in Tanzania. Request location permission when nearby services need it; add other currencies as supported markets are introduced.',42,718,511,8,muted,leading=12)
    footer(c,5)

replacements={0:make_page(page_cover),1:make_page(page_product),2:make_page(page_visual),3:make_page(page_flow),4:make_page(page_steps)}
writer=PdfWriter()
for i,page in enumerate(reader.pages): writer.add_page(replacements.get(i,page))
writer.add_metadata({'/Title':'JAYTRIX Connect — Design Brief','/Author':'JAYTRIX SYSTEMS'})
tmp=path.with_suffix('.tmp.pdf')
with tmp.open('wb') as f: writer.write(f)
tmp.replace(path)
