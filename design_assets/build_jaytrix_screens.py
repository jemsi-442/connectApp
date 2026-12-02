from reportlab.pdfgen import canvas
from reportlab.lib.pagesizes import A4, landscape
from reportlab.lib.colors import HexColor, white
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.lib.utils import ImageReader
from reportlab.platypus import Paragraph
from reportlab.lib.styles import ParagraphStyle
from reportlab.lib.enums import TA_LEFT
import os, textwrap
from typing import NamedTuple

ROOT='/home/jaykali/connectApp'
OUT=os.path.join(ROOT,'JAYTRIX-Connect-UI-Flow-Design.pdf')
LOGO=os.path.join(ROOT,'design_assets','jaytrix-logo-crop.png')
OFFICIAL_ICON=os.path.join(ROOT,'design_assets','jaytrix-official-icon.png')
PHOTO={k:os.path.join(ROOT,'design_assets',v) for k,v in [
    ('home','house-exterior.jpg'),('home2','house-interior.jpg'),('car','car-listing-v2.jpg'),('coupe','car-listing.jpg'),
    ('food','food-pasta.jpg'),('food2','food-burger.jpg'),('food3','food-salad.jpg'),
    ('service','service-electrician.jpg'),('service2','profile-man.jpg'),('service3','profile-woman.jpg'),
    ('people','profile-woman.jpg'),('people2','profile-man.jpg'),
    ('people3','profile-woman-2.jpg'),('people4','profile-man-2.jpg'),
    ('darwallpaper','dar-salaam-phone-background.jpg')
]}
W,H=landscape(A4)
NAVY=HexColor('#082B61'); DEEP=HexColor('#071B39'); BLUE=HexColor('#1478F2'); CYAN=HexColor('#54B8FF')
INK=HexColor('#172335'); MUTED=HexColor('#718096'); PALE=HexColor('#F3F7FC'); LINE=HexColor('#DFE7F0')
GREEN=HexColor('#19A78E'); RED=HexColor('#E85579'); GOLD=HexColor('#F5B941')
pdfmetrics.registerFont(TTFont('DV','/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'))
pdfmetrics.registerFont(TTFont('DVB','/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'))
c=canvas.Canvas(OUT,pagesize=(W,H)); c.setTitle('JAYTRIX Connect — UI Flow Design'); c.setAuthor('JAYTRIX SYSTEMS')
PW,PH=390,844
YMAX=H

def ptext(text,x,y,w,size=10,color=INK,bold=False,leading=None):
    st=ParagraphStyle('x',fontName='DVB' if bold else 'DV',fontSize=size,leading=leading or size*1.4,textColor=color,alignment=TA_LEFT)
    p=Paragraph(text,st); _,hh=p.wrap(w,1000); p.drawOn(c,x,YMAX-y-hh); return hh
def rr(x,y,w,h,r=12,fill=white,stroke=None,lw=.8):
    # Soft card treatment inspired by the supplied mobile reference: a quiet
    # cool shadow, generous corner radius and a low-contrast outline.
    if stroke and fill == white and h >= 36 and r >= 10:
        c.saveState()
        c.setFillColor(HexColor('#EAF0F7'))
        c.roundRect(x,YMAX-(y+2)-h,w,h,r,fill=1,stroke=0)
        c.restoreState()
        if stroke == LINE:
            stroke = HexColor('#E8EEF5')
    c.setFillColor(fill); c.setStrokeColor(stroke or fill); c.setLineWidth(lw); c.roundRect(x,YMAX-y-h,w,h,r,fill=1,stroke=1 if stroke else 0)
def line(x1,y1,x2,y2,color=LINE,width=1):
    c.setStrokeColor(color); c.setLineWidth(width); c.line(x1,YMAX-y1,x2,YMAX-y2)
def txt(s,x,y,size=10,color=INK,bold=False,align='left'):
    c.setFont('DVB' if bold else 'DV',size); c.setFillColor(color)
    if align=='center': c.drawCentredString(x,YMAX-y-size,s)
    elif align=='right': c.drawRightString(x,YMAX-y-size,s)
    else: c.drawString(x,YMAX-y-size,s)
def pill(label,x,y,w,active=False):
    rr(x,y,w,29,15,BLUE if active else white,None if active else LINE)
    txt(label,x+w/2,y+8,8,white if active else MUTED,active,'center')
def topbar(title,back=True,action='⋯'):
    txt('‹' if back else 'JT',20,55,22,NAVY,True)
    txt(title,55,61,15,DEEP,True)
    txt(action,365,62,18,BLUE,True,'center')
def searchbar(label='Search',y=96):
    rr(20,y,350,43,13,PALE)
    c.setStrokeColor(MUTED)
    c.setLineWidth(1.5)
    c.circle(41, YMAX-y-19, 5, stroke=1, fill=0)
    line(45, y+23, 50, y+28, MUTED, 1.5)
    txt(label,61,y+14,9,MUTED)
    txt('☷',348,y+13,12,BLUE,True,'center')
def bottom(active='Home'):
    line(2,784,PW-2,784)
    labels=['Home','Assets','Food','Services','Connect','Profile']
    glyph=['⌂','▦','◉','⚒','♡','●']
    for i,(lab,g) in enumerate(zip(labels,glyph)):
        x=32+i*65
        color=BLUE if lab==active else HexColor('#99A5B5')
        txt(g,x,793,14,color,True,'center'); txt(lab,x,816,6.5,color,lab==active,'center')
def header(title,sub=None,y=57):
    txt(title,20,y,19,DEEP,True)
    if sub: txt(sub,20,y+25,9,MUTED)
def photo(x,y,w,h,kind='home',stock=False, *, circular=False):
    if kind in PHOTO and (w < 220 or stock):
        c.saveState()
        radius = min(w, h)/2 if circular else min(14, max(9, min(w, h)*.12))
        path=c.beginPath(); path.roundRect(x,YMAX-y-h,w,h,radius); c.clipPath(path,stroke=0,fill=0)
        c.setFillColor(white); c.rect(x,YMAX-y-h,w,h,fill=1,stroke=0)
        im=ImageReader(PHOTO[kind]); iw,ih=im.getSize(); scale=max(w/iw,h/ih); dw,dh=iw*scale,ih*scale
        draw_y=YMAX-y-h+(h-dh)/2
        c.drawImage(im,x+(w-dw)/2,draw_y,dw,dh,mask='auto')
        c.restoreState()
        if kind not in ('dar','darwallpaper'):
            c.setStrokeColor(HexColor('#E8EEF5')); c.setLineWidth(.5); c.roundRect(x,YMAX-y-h,w,h,radius,fill=0,stroke=1)
        return
    # Editorial placeholder artwork in the selected brand palette.
    colorset={'home':('#A7D6F3','#287BA9'),'food':('#FFDBAE','#D96E3D'),'service':('#C9E2FF','#447BB6'),'people':('#D9C9F7','#615A9A'),'city':('#9CC6E7','#173F70'),'car':('#C6DBE7','#557B95')}
    sky,base=colorset.get(kind,colorset['home']); rr(x,y,w,h,9,HexColor(sky))
    c.setFillColor(HexColor(base)); c.rect(x,YMAX-y-h,w,h*.35,fill=1,stroke=0)
    if kind in ('home','city'):
        for bx,bh in [(x+w*.1,h*.37),(x+w*.27,h*.50),(x+w*.53,h*.32),(x+w*.72,h*.45)]:
            c.setFillColor(HexColor('#E7F2FA')); c.rect(bx,YMAX-y-h*.55,bh*.50,bh,fill=1,stroke=0)
        c.setFillColor(HexColor('#F2D596')); c.circle(x+w*.79,YMAX-y-h*.23,5,fill=1,stroke=0)
    elif kind=='food':
        c.setFillColor(HexColor('#F9F0D8')); c.circle(x+w*.5,YMAX-y-h*.48,min(h,w)*.29,fill=1,stroke=0)
        c.setFillColor(HexColor('#CD6642')); c.circle(x+w*.5,YMAX-y-h*.48,min(h,w)*.22,fill=1,stroke=0)
        c.setFillColor(HexColor('#64A374')); c.circle(x+w*.47,YMAX-y-h*.47,4,fill=1,stroke=0)
    elif kind=='car':
        c.setFillColor(HexColor('#F7F9FC')); c.roundRect(x+w*.18,YMAX-y-h*.63,w*.62,h*.22,8,fill=1,stroke=0)
        c.setFillColor(HexColor('#384B60')); c.circle(x+w*.32,YMAX-y-h*.67,5,fill=1,stroke=0); c.circle(x+w*.68,YMAX-y-h*.67,5,fill=1,stroke=0)
    else:
        c.setFillColor(HexColor('#F3EFFB')); c.circle(x+w*.5,YMAX-y-h*.46,min(h,w)*.25,fill=1,stroke=0)
        c.setFillColor(HexColor(base)); c.circle(x+w*.5,YMAX-y-h*.43,min(h,w)*.17,fill=1,stroke=0)
def service_icon(kind,cx,y,size=22,color=BLUE):
    """Draw compact line icons for service categories using the brand stroke."""
    c.saveState(); c.setStrokeColor(color); c.setFillColor(color); c.setLineWidth(1.7); c.setLineCap(1); c.setLineJoin(1)
    def seg(x1,y1,x2,y2,w=None):
        if w: c.setLineWidth(w)
        c.line(x1,YMAX-y1,x2,YMAX-y2)
    if kind=='Plumber':
        seg(cx-6,y+3,cx-6,y+11); seg(cx-6,y+11,cx+5,y+11); seg(cx+5,y+11,cx+5,y+17); seg(cx+5,y+17,cx+9,y+17)
        c.circle(cx+9,YMAX-(y+20),1.5,fill=1,stroke=0)
    elif kind=='Electrician':
        p=c.beginPath(); p.moveTo(cx+2,YMAX-(y+1)); p.lineTo(cx-6,YMAX-(y+12)); p.lineTo(cx-1,YMAX-(y+12)); p.lineTo(cx-3,YMAX-(y+22)); p.lineTo(cx+7,YMAX-(y+9)); p.lineTo(cx+2,YMAX-(y+9)); p.close(); c.drawPath(p,stroke=0,fill=1)
    elif kind=='Carpenter':
        seg(cx-7,y+5,cx+6,y+5,2.4); seg(cx-4,y+5,cx-4,y+9,2.4); seg(cx+4,y+5,cx+4,y+9,2.4); seg(cx-1,y+7,cx+5,y+19,2.5)
    elif kind=='Cleaning':
        seg(cx,y+2,cx,y+16); seg(cx-7,y+9,cx+7,y+9); seg(cx-5,y+4,cx+5,y+14); seg(cx-5,y+14,cx+5,y+4)
        seg(cx+8,y+15,cx+8,y+21,1.2); seg(cx+5,y+18,cx+11,y+18,1.2)
    elif kind=='Technician':
        seg(cx-6,y+18,cx+4,y+8,2.2); c.circle(cx-7,YMAX-(y+19),3,fill=0,stroke=1); c.circle(cx+5,YMAX-(y+7),3,fill=0,stroke=1)
        seg(cx+3,y+5,cx+7,y+9,1.2); seg(cx-9,y+16,cx-5,y+20,1.2)
    elif kind=='Painter':
        seg(cx-6,y+20,cx+3,y+11,2.2); seg(cx+1,y+10,cx+7,y+4,2.2); seg(cx+3,y+12,cx+9,y+6,2.2); seg(cx+6,y+3,cx+10,y+7,2.2)
    elif kind=='Moving':
        c.roundRect(cx-10,YMAX-(y+15),13,9,1.5,fill=0,stroke=1); c.rect(cx+3,YMAX-(y+15),7,6,fill=0,stroke=1)
        c.circle(cx-6,YMAX-(y+17),2,fill=0,stroke=1); c.circle(cx+6,YMAX-(y+17),2,fill=0,stroke=1)
    elif kind=='More':
        for dx in (-6,0,6): c.circle(cx+dx,YMAX-(y+11),1.6,fill=1,stroke=0)
    elif kind=='Top service providers':
        p=c.beginPath()
        for i in range(10):
            import math
            a=math.pi/2+i*math.pi/5; r=8 if i%2==0 else 3.5; px=cx+math.cos(a)*r; py=YMAX-(y+10+math.sin(a)*r)
            (p.moveTo if i==0 else p.lineTo)(px,py)
        p.close(); c.drawPath(p,stroke=0,fill=1)
    c.restoreState()
def food_filter_icon(kind,cx,y,color=BLUE):
    """Draw category-specific food filter icons in the same light line style."""
    c.saveState(); c.setStrokeColor(color); c.setFillColor(color); c.setLineWidth(1.6); c.setLineCap(1); c.setLineJoin(1)
    def seg(x1,y1,x2,y2): c.line(x1,YMAX-y1,x2,YMAX-y2)
    if kind=='All':
        seg(cx,y+1,cx,y+16); seg(cx-7,y+8,cx+7,y+8); seg(cx-5,y+3,cx+5,y+13); seg(cx-5,y+13,cx+5,y+3)
    elif kind=='Local':
        seg(cx-8,y+9,cx+8,y+9); seg(cx-7,y+9,cx-5,y+16); seg(cx-5,y+16,cx+5,y+16); seg(cx+5,y+16,cx+7,y+9)
        seg(cx-4,y+6,cx-4,y+3); seg(cx,y+6,cx,y+2); seg(cx+4,y+6,cx+4,y+3)
    elif kind=='Fast food':
        p=c.beginPath(); p.moveTo(cx-8,YMAX-(y+9)); p.curveTo(cx-8,YMAX-(y+1),cx+8,YMAX-(y+1),cx+8,YMAX-(y+9)); p.close(); c.drawPath(p,stroke=1,fill=0)
        seg(cx-8,y+10,cx+8,y+10); seg(cx-7,y+13,cx+7,y+13); seg(cx-6,y+16,cx+6,y+16)
    elif kind=='Drinks':
        seg(cx-7,y+6,cx+7,y+6); seg(cx-6,y+6,cx-4,y+17); seg(cx-4,y+17,cx+4,y+17); seg(cx+4,y+17,cx+6,y+6)
        seg(cx+1,y+6,cx+5,y+1); seg(cx+5,y+1,cx+7,y+2)
    elif kind=='Vegan':
        p=c.beginPath(); p.moveTo(cx-8,YMAX-(y+16)); p.curveTo(cx-9,YMAX-(y+5),cx+2,YMAX-(y+1),cx+8,YMAX-(y+2)); p.curveTo(cx+8,YMAX-(y+12),cx+1,YMAX-(y+18),cx-8,YMAX-(y+16)); p.close(); c.drawPath(p,stroke=1,fill=0)
        seg(cx-7,y+15,cx+6,y+4); seg(cx-1,y+10,cx-2,y+5); seg(cx+2,y+8,cx+6,y+9)
    c.restoreState()
def card_title(title,subtitle,x,y,w):
    txt(title,x,y,10,DEEP,True); txt(subtitle,x,y+17,8,MUTED)
def bottom_sheet_button(label,y=730):
    rr(20,y,350,46,12,BLUE); txt(label,195,y+14,10,white,True,'center')
def phone_bg():
    # device bezel and white screen
    rr(-6,-5,402,854,38,HexColor('#172335'))
    rr(2,2,386,840,31,white)
    txt('9:41',22,13,9,INK,True); txt('●  ▰  ◔',363,13,8,INK,True,'right')
    line(20,39,370,39,LINE,.7)
def thumb_card(x, y, w, title, sub, kind, detail):
    portrait = kind.startswith('people')
    image_height = w - 12 if portrait else 100
    rr(x, y, w, image_height + 86, 18, white, LINE)
    photo(x + 6, y + 6, w - 12, image_height, kind, stock=True)
    if not portrait:
        rr(x + w - 37, y + 13, 24, 24, 12, white)
        txt('♡', x + w - 25, y + 15, 14, NAVY, True, 'center')
    caption = y + image_height + 13
    txt(title, x + 12, caption, 11, DEEP, True)
    txt(sub, x + 12, caption + 20, 8, INK)
    txt(detail, x + 12, caption + 43, 8, MUTED)
def asset_card(x, y, title, price, terms, detail, image):
    rr(x, y, 170, 228, 18, white, LINE)
    photo(x+6, y+6, 158, 121, image, stock=True)
    rr(x+133, y+13, 24, 24, 12, white)
    txt('♡', x+145, y+15, 14, NAVY, True, 'center')
    txt(terms, x+12, y+138, 8, BLUE, True)
    txt(price, x+12, y+154, 13, DEEP, True)
    txt(title, x+12, y+178, 10, INK)
    txt(detail, x+12, y+201, 8, MUTED)


class Dish(NamedTuple):
    name: str
    description: str
    image: str
    price: int
    quantity: int


food_box_menu = (
    Dish('House burger', 'Cheese, lettuce and house sauce', 'food2', 12000, 1),
    Dish('Veggie bowl', 'Avocado, chickpeas and greens', 'food3', 9000, 1),
    Dish('Tomato basil pasta', 'Ribbon pasta with grated cheese', 'food', 10000, 0),
)
delivery_fee = 2500
basket = [dish for dish in food_box_menu if dish.quantity]
basket_subtotal = sum(dish.price * dish.quantity for dish in basket)


def tzs(amount):
    return f'TZS {amount:,}'


ORDER_QUESTION = 'Could you check when my order will arrive? The delivery estimate has changed twice.'
ORDER_REPLY = 'Your rider has picked up the order. The latest estimate is 12 minutes.'


ALTERNATE_VISIT_TIME = '2:00 PM'
WIFI_REQUEST = 'Please set up my new router and check the Wi-Fi signal in the back room.'
WIFI_REPLY = 'I can come on Saturday at 10 am. Does that work for you?'


WIFI_REVIEW_STARS = 4
WIFI_REVIEW_TEXT = 'The new router reaches the back room. I would have appreciated a clearer arrival time.'


def linked_button(label, destination, y=734):
    bottom_sheet_button(label, y)
    c.linkRect(label, destination, (20, YMAX-y-46, 370, YMAX-y), relative=1, thickness=0)


def quantity_control(x, y, quantity):
    rr(x, y, 78, 30, 15, HexColor('#EAF4FF'))
    txt('−', x+14, y+5, 12, BLUE, True, 'center')
    txt(str(quantity), x+39, y+7, 10, DEEP, True, 'center')
    txt('+', x+64, y+5, 12, BLUE, True, 'center')


screens=[
('01','Splash','App launch → welcome','Brand-first opening with a short transition into onboarding.','Welcome / account setup', 'splash'),
('02','Welcome','Splash → welcome','Introduce the one-app community idea and present a clear sign-in path.','Create account / log in', 'welcome'),
('03','Create account','Welcome → sign up','Create an account with email or phone and show password guidance and legal terms.','Log in','auth'),
('04','Log in','Welcome → existing account','Sign in with email or phone, access password recovery and provide a clear registration path.','Home / password recovery','login'),
('05','Password recovery','Log in → recover access','Send an email reset link or a phone verification code.','Verify contact / open email link','reset'),
('06','Verify recovery contact','Password recovery → verification','Confirm a phone number with a code or open the secure reset link sent by email.','Create a new password','reset_code'),
('07','Create a new password','Verified contact → password update','Set and confirm a new password after recovery contact verification.','Password updated','reset_new'),
('08','Password updated','Password update → confirmation','Confirm the password change and return the person to sign in.','Sign in with the new password','reset_done'),
('09','Home dashboard','Account → category discovery','Universal search, device-detected area, four service areas, market-aware pricing and a persistent bottom bar.','Assets / Food / Services / Connect','home'),
('10','Assets search','Home → asset results','Search rentals and sales with market-aware location, price and asset filters.','Asset details','assets'),
('11','Asset details','Assets result → contact','Show gallery, price with local currency, location, features and a direct contact action.','Open photos or message the owner','assetdetail'),
('12','Food discovery','Home → local food','Display food categories and restaurants only where ordering is supported.','Restaurant menu','food'),
('13','Restaurant menu','Food card → menu','Restaurant information, delivery area, menu sections, item choices and add-to-cart actions.','Cart and checkout','menu'),
('14','Cart & checkout','Menu → place order','Review items, delivery address, fees and payment methods available in that market.','Order tracking','cart'),
('15','Services search','Home → providers','Browse categories and providers serving the detected or selected area; show coverage and starting prices clearly.','Service provider details','services'),
('16','Provider details','Provider result → request','Provider profile, reviews, coverage, service options and contact/request action.','Create a service request','provider'),
('17','Service request','Provider details → request','Collect the job details, preferred time, location and budget before contacting a provider.','Request sent confirmation','service_request'),
('18','Request sent','Service request → confirmation','Confirm that the request was received and show the provider conversation as the next step.','Open conversation with provider','service_sent'),
('19','Service conversation','Request receipt or Messages → provider chat','Show the submitted job and proposed visit time together so the customer can reply before agreeing to an appointment.','Review the proposed visit or reply in Messages','service_chat'),
('20','Review proposed visit','Provider chat → visit proposal','Show the date, time and time zone at the service location before the customer accepts the visit.','Confirm the visit or suggest another time','visit_review'),
('21','Visit confirmed','Confirm visit → appointment','Give the customer a record of the agreed time, provider and service request.','Back to services','visit_confirmed'),
('22','Suggest another time','Review visit → suggest a time','Review the requested date and time in the service location’s time zone before sending the suggestion.','Send suggestion or return to review','visit_suggest'),
('23','Awaiting provider reply','Send suggestion → pending request','Show which time the customer requested and whose response is needed before a visit can be booked.','When the provider replies, open Notifications','visit_pending'),
('24','Provider accepted your time','Visit notification → appointment','Show the provider’s acceptance alongside the agreed visit time and original request.','Back to services','visit_accepted'),
('25','Service completed','Completion notification → service summary','Identify the completed job before inviting the customer to review it.','Write a review or return to services','service_completed'),
('26','Review the visit','Completed service → review','Let the customer rate the visit and see where their feedback will appear.','Submit review','service_review'),
('27','Review submitted','Submit review → receipt','Show the feedback submitted for the completed job.','View public review or return to services','service_review_done'),
('28','Provider reviews','Review submitted or provider profile → reviews','Show the rating distribution and recent feedback for the provider.','Return to provider profile','provider_reviews'),
('29','Connect discovery','Home → people','Separate Friends and Dating discovery, show the active area and preferences, and apply eligibility rules before showing Dating profiles.','Open a member profile','connect'),
('30','Member profile','Connect card → profile','Profile cover, identity, community metrics, about, interests and user-controlled connection actions.','Message or safety options','member'),
('31','Report or block','Member profile → safety options','Let people report a clear concern, block contact separately and understand what happens next.','Report submitted confirmation','safety'),
('32','Report submitted','Report or block → confirmation','Confirm receipt privately and provide clear routes back to discovery and safety settings.','Back to Connect or safety settings','safety_done'),
('33','Messages inbox','Home / profile → Messages','Show recent conversations, unread activity and whether each thread started from a profile, service request, asset or order.','Open a conversation','inbox'),
('34','Conversation','Messages inbox / profile → conversation','Keep conversations connected to their starting profile or item and make that context easy to revisit.','Return to inbox or profile / item','chat'),
('35','Create a post','Home → publish','One guided form for Asset, Food or Service; categories change fields without changing the flow.','Review post','create'),
('36','Post preview','Create a post → review','Let people verify the content, market currency and audience before making a post visible.','Edit details or publish','preview'),
('37','Post published','Review post → confirmation','Confirm publication, show the new post and provide clear routes to view, share or manage it.','View, share or manage your post','publish_done'),
('38','Order tracking','Checkout → delivery status','Show live order milestones, a clearly labeled delivery estimate and a direct way to contact support.','View order details or contact support','tracking'),
('39','Order details','Tracking → order details','Review the ordered dishes, delivery fee, total and delivery address.','Return to tracking','order_details'),
('40','Contact order support','Tracking → contact support','Carry the restaurant and order number into the request so the customer only needs to describe the issue.','Send request or return to tracking','order_help'),
('41','Support request received','Send request → receipt','Confirm which order the request concerns and show the message that was sent.','Open support chat or return to tracking','order_help_sent'),
('42','Order support chat','Request receipt or Messages → support chat','Keep the original delivery question and the support reply together with a link to the order.','Track order or return to Messages','order_support_chat'),
('43','Profile & settings','Bottom navigation → account','Manage identity, posts, saved items, detected location, local currency and privacy.','Return to Home','profile'),
('44','Notifications','Home bell → activity','Group relevant order, message and service updates; distinguish unread items and their destination.','Open the related message or order','notifications'),
('45','No results & recovery','Any discovery search → no matches','Explain the empty state and offer useful next steps: clear filters, widen the area or change the search.','Return to updated results','empty'),
]

review_filters = {f'provider_reviews_{stars}': stars for stars in range(5, 0, -1)}
for destination, stars in review_filters.items():
    screens.append((f'{len(screens)+1:02}', f'Provider reviews · {stars} star' + ('s' if stars > 1 else ''),
                    'Provider reviews → rating filter',
                    'Show recent feedback at the selected rating, with the overall score kept in view.',
                    'Choose another rating or show all reviews', destination))

apartment_gallery = {
    'apartment_exterior': ('Exterior', 'home'),
    'apartment_interior': ('Living area', 'home2'),
}
for destination, (caption, _) in apartment_gallery.items():
    screens.append((f'{len(screens)+1:02}', f'Apartment photos · {caption}',
                    'Property details → photos', 'Show the full photo and let people switch views using labeled thumbnails.',
                    'Choose a photo or return to the listing', destination))


def draw_screen(kind):
    global YMAX
    YMAX=PH
    phone_bg()
    if kind=='splash':
        photo(2,39,386,803,'darwallpaper',stock=True)
        c.saveState(); c.setFillColor(DEEP); c.setFillAlpha(.30); c.rect(2,YMAX-842,386,803,fill=1,stroke=0); c.restoreState()
        icon_size=132; icon_x=(PW-icon_size)/2; icon_top=190
        c.drawImage(ImageReader(OFFICIAL_ICON),icon_x,YMAX-icon_top-icon_size,icon_size,icon_size,mask='auto')
        txt('JAYTRIX',195,359,25,white,True,'center'); txt('CONNECT',195,390,11,CYAN,True,'center')
        txt('Technology  |  Innovation  |  Excellence',195,423,8,HexColor('#E6EFFA'),False,'center')
        rr(145,760,100,5,3,HexColor('#D8E7F7'))
    elif kind=='welcome':
        c.setFillColor(white); c.rect(2,YMAX-842,386,803,fill=1,stroke=0)
        c.drawImage(ImageReader(OFFICIAL_ICON),20,YMAX-55-36,36,36,mask='auto')
        txt('JAYTRIX CONNECT',66,59,10,DEEP,True)
        txt('A connected experience',365,62,7,MUTED,False,'right')
        photo(20,106,210,267,'home',stock=True)
        photo(242,106,128,126,'food2',stock=True)
        photo(242,247,128,126,'people3',stock=True)
        rr(31,328,132,31,10,DEEP); txt('Find a place to call home',42,337,6.7,white,True)
        rr(250,194,64,25,12,DEEP); txt('Food',282,201,7,white,True,'center')
        rr(250,335,82,25,12,DEEP); txt('Connect',291,342,7,white,True,'center')
        ptext('Your community,<br/>connected.',20,395,350,22,DEEP,True,leading=27)
        ptext('Find assets, food, services and people in one simple app.',20,454,345,8.5,MUTED,leading=12)
        txt('Explore',20,499,8,BLUE,True)
        for i,(label,glyph) in enumerate([('Assets','⌂'),('Food','◉'),('Services','⚒'),('Connect','♡')]):
            x=20+i*89; rr(x,518,79,55,11,PALE); txt(glyph,x+39,523,12,BLUE,True,'center'); txt(label,x+39,546,7,INK,True,'center')
        bottom_sheet_button('Get started',656)
        txt('Already have an account?  Log in',195,721,8,BLUE,True,'center')
    elif kind=='auth':
        txt('‹',20,51,22,NAVY,True); c.drawImage(ImageReader(OFFICIAL_ICON),54,YMAX-55-30,30,30,mask='auto')
        txt('JAYTRIX CONNECT',93,59,9,DEEP,True); txt('Help',365,61,8,BLUE,True,'right')
        txt('Create your account',20,105,20,DEEP,True)
        ptext('One account for the things you need, every day.',20,134,345,8.5,MUTED,leading=12)
        rr(20,166,350,45,13,PALE)
        rr(24,170,170,37,10,white,LINE); txt('Create account',109,182,8,BLUE,True,'center')
        txt('Log in',280,182,8,MUTED,True,'center')
        fields=[('FULL NAME','Your name','●'),('EMAIL OR PHONE','name@example.com or phone number','✉'),('PASSWORD','At least 8 characters','◆')]
        for label,placeholder,icon in fields:
            y={'FULL NAME':228,'EMAIL OR PHONE':307,'PASSWORD':386}[label]
            txt(label,20,y,7,MUTED,True); rr(20,y+15,350,48,12,white,LINE)
            txt(icon,35,y+29,10,BLUE,True); txt(placeholder,57,y+30,8,HexColor('#98A4B3'))
            if label=='PASSWORD': txt('Show',351,y+30,7,BLUE,True,'right')
        txt('Use at least 8 characters to help keep your account safe.',20,456,7,MUTED)
        rr(20,482,350,48,13,BLUE); txt('Create account',195,497,9,white,True,'center'); txt('→',344,495,13,white,True,'center')
        txt('OR SIGN UP WITH',195,553,7,MUTED,True,'center'); line(20,557,102,557); line(288,557,370,557)
        rr(20,575,165,43,12,white,LINE); txt('Google',102,590,8,INK,True,'center')
        rr(205,575,165,43,12,white,LINE); txt('Apple',287,590,8,INK,True,'center')
        ptext('By continuing, you agree to our <b>Terms</b> and <b>Privacy Policy</b>.',30,635,330,7,MUTED,leading=10)
    elif kind=='login':
        txt('‹',20,51,22,NAVY,True); c.drawImage(ImageReader(OFFICIAL_ICON),54,YMAX-55-30,30,30,mask='auto')
        txt('JAYTRIX CONNECT',93,59,9,DEEP,True); txt('Help',365,61,8,BLUE,True,'right')
        txt('Welcome back',20,105,20,DEEP,True)
        ptext('Sign in to continue to JAYTRIX Connect.',20,134,345,8.5,MUTED,leading=12)
        rr(20,166,350,45,13,PALE)
        txt('Create account',109,182,8,MUTED,True,'center')
        rr(196,170,170,37,10,white,LINE); txt('Log in',281,182,8,BLUE,True,'center')
        for label,placeholder,y,icon in [('EMAIL OR PHONE','name@example.com or phone number',235,'✉'),('PASSWORD','Enter your password',322,'◆')]:
            txt(label,20,y,7,MUTED,True); rr(20,y+15,350,48,12,white,LINE)
            txt(icon,35,y+29,10,BLUE,True); txt(placeholder,57,y+30,8,HexColor('#98A4B3'))
            if label=='PASSWORD': txt('Show',351,y+30,7,BLUE,True,'right')
        txt('Forgot password?',365,400,7,BLUE,True,'right')
        rr(20,426,350,48,13,BLUE); txt('Log in',195,441,9,white,True,'center'); txt('→',344,439,13,white,True,'center')
        txt('OR CONTINUE WITH',195,498,7,MUTED,True,'center'); line(20,502,102,502); line(288,502,370,502)
        rr(20,520,165,43,12,white,LINE); txt('Google',102,535,8,INK,True,'center')
        rr(205,520,165,43,12,white,LINE); txt('Apple',287,535,8,INK,True,'center')
        ptext('By continuing, you agree to our <b>Terms</b> and <b>Privacy Policy</b>.',30,584,330,7,MUTED,leading=10)
    elif kind=='reset':
        topbar('Password recovery')
        header('Reset your password','Get secure recovery instructions.',101)
        rr(20,176,350,52,12,PALE); txt('01',38,192,9,BLUE,True); txt('VERIFY YOUR ACCOUNT',68,192,8,DEEP,True)
        txt('EMAIL OR PHONE',20,250,7,MUTED,True)
        rr(20,267,350,50,12,white,LINE); txt('✉',35,283,12,BLUE,True); txt('Enter your email or phone',59,285,8,HexColor('#98A4B3'))
        rr(20,340,350,91,12,HexColor('#EAF4FF'))
        c.setFillColor(white); c.circle(48,YMAX-370,16,fill=1,stroke=0); txt('✓',48,362,11,GREEN,True,'center')
        txt('Private and secure',75,353,8,DEEP,True)
        ptext('We’ll send a reset link by email or a verification code by text. Never share your code.',75,373,270,7.5,MUTED,leading=11)
        bottom_sheet_button('Send recovery instructions',461)
        txt('Remembered your password?  Log in',195,526,8,BLUE,True,'center')
    elif kind=='reset_code':
        topbar('Verify recovery contact')
        header('Check your messages','Enter the code sent to your phone.',101)
        rr(20,176,350,54,12,PALE); txt('TEXT MESSAGE',34,187,6.5,MUTED,True); txt('•••• ••42',34,204,8,DEEP,True); txt('Change',355,198,7,BLUE,True,'right')
        txt('VERIFICATION CODE',20,260,7,MUTED,True)
        for i in range(6):
            x=20+i*59; rr(x,278,49,53,11,white,LINE,1); txt('—',x+24,295,12,HexColor('#B6C2D1'),False,'center')
        txt('Enter the 6-digit code we sent.',20,348,7.5,MUTED)
        txt('Resend code',20,383,8,BLUE,True); txt('Use email reset link instead',365,383,7,BLUE,True,'right')
        rr(20,426,350,58,12,HexColor('#EAF4FF')); txt('Keep your account safe',34,438,8,DEEP,True); ptext('Only enter a recovery code in the JAYTRIX Connect app.',34,456,315,7.5,MUTED,leading=10)
        bottom_sheet_button('Verify code',521)
        txt('Need help?  Contact support',195,586,8,BLUE,True,'center')
    elif kind=='reset_new':
        topbar('New password')
        header('Create a new password','Choose a strong password you have not used here before.',101)
        txt('NEW PASSWORD',20,205,7,MUTED,True); rr(20,222,350,49,12,white,LINE); txt('At least 8 characters',35,238,8,HexColor('#98A4B3')); txt('Show',354,238,7,BLUE,True,'right')
        txt('CONFIRM NEW PASSWORD',20,294,7,MUTED,True); rr(20,311,350,49,12,white,LINE); txt('Enter your password again',35,327,8,HexColor('#98A4B3')); txt('Show',354,327,7,BLUE,True,'right')
        rr(20,389,350,70,12,HexColor('#EAF4FF')); txt('Password checklist',34,401,8,DEEP,True); txt('✓  At least 8 characters',34,419,7.5,GREEN,True); txt('•  Both entries must match',34,437,7.5,MUTED)
        bottom_sheet_button('Update password',489)
    elif kind=='reset_done':
        topbar('Password updated',False,'✓')
        c.setFillColor(HexColor('#E8F7F2')); c.circle(195,YMAX-210,39,fill=1,stroke=0); txt('✓',195,190,28,GREEN,True,'center')
        txt('Your password has been updated',195,276,14,DEEP,True,'center')
        ptext('You can now sign in with your new password. If you did not make this change, contact support.',43,308,304,8,MUTED,leading=12)
        rr(20,390,350,64,12,PALE); txt('ACCOUNT SECURITY',34,403,7,BLUE,True); ptext('Keep your password private and do not reuse it on other accounts.',34,422,315,7.5,INK,leading=10)
        bottom_sheet_button('Go to sign in',483)
    elif kind=='home':
        txt('JAYTRIX',20,54,11,BLUE,True); txt('Good morning, Amara',20,75,17,DEEP,True); txt('●',360,61,12,BLUE,True,'center')
        rr(20,105,350,35,11,HexColor('#EAF4FF')); txt('⌖',33,112,13,BLUE,True); txt('Using device location',55,116,8,INK,True); txt('Change',354,117,7,BLUE,True,'right')
        searchbar('Search people, services, assets...',148)
        photo(20,201,350,135,'home2',stock=True); rr(31,258,180,63,12,DEEP)
        txt('Find what you need',43,268,13,white,True); txt('Homes • Food • Services • More',43,291,6.5,HexColor('#D9E8F8'))
        txt('Explore',20,350,13,DEEP,True)
        categories = [
            ('Assets', '⌂', 'Buy or rent', '#EDF3FE'),
            ('Food', '◉', 'Order a meal', '#FFF2EA'),
            ('Services', '⚒', 'Find a professional', '#EAF6F4'),
            ('Connect', '♡', 'Meet people', '#F7EFF7'),
        ]
        for i, (name, icon, hint, tint) in enumerate(categories):
            x = 20 + (i % 2) * 180
            y = 377 + (i // 2) * 68
            rr(x, y, 170, 59, 16, HexColor(tint))
            txt(icon, x + 24, y + 15, 18, NAVY, True, 'center')
            txt(name, x + 45, y + 10, 11, DEEP, True)
            txt(hint, x + 45, y + 30, 8, INK)
        txt('Popular nearby',20,523,13,DEEP,True); txt('See all',365,526,8,BLUE,True,'right')
        thumb_card(20,552,170,'Homes for rent','From TZS 850,000 / month','home','Browse homes')
        thumb_card(200,552,170,'Top rated meals','Restaurants near you','food','Browse food')
        bottom('Home')
    elif kind=='assets':
        topbar('Assets',False,'♡'); searchbar('Homes, cars, land...')
        pill('All',20,153,53,True); pill('Homes',80,153,67); pill('Cars',154,153,57); pill('Land',218,153,57); pill('Rooms',282,153,75)
        txt('24 results',20,198,10,DEEP,True); txt('Filter  ⌄',365,198,8,BLUE,True,'right')
        listings = [
            ('Modern apartment', 'TZS 1,450,000', 'Monthly rent', '2 beds  ·  74 m²', 'home'),
            ('Family house', 'TZS 285,000,000', 'For sale', '3 bedrooms', 'home2'),
            ('Hybrid compact car', 'TZS 18,900,000', 'For sale', 'Hybrid', 'car'),
            ('Sport coupe', 'TZS 180,000', 'Daily rental', '2 doors', 'coupe'),
        ]
        for i, listing in enumerate(listings):
            asset_card(20 + (i % 2)*180, 225 + (i // 2)*243, *listing)
        c.linkRect('Open Modern apartment', 'assetdetail', (20, YMAX-453, 190, YMAX-358), relative=1, thickness=0)
        c.linkRect('Open apartment photo', 'assetdetail', (26, YMAX-352, 146, YMAX-231), relative=1, thickness=0)
        bottom('Assets')
    elif kind=='assetdetail':
        topbar('Property details', True, '♡')
        c.linkRect('Back to results', 'assets', (12, YMAX-90, 51, YMAX-45), relative=1, thickness=0)
        photo(20, 99, 350, 230, 'home', stock=True)
        rr(234, 282, 124, 34, 17, white)
        txt(f'View {len(apartment_gallery)} photos', 296, 292, 10, DEEP, True, 'center')
        c.linkRect('Open apartment photos', 'apartment_exterior', (20, YMAX-329, 370, YMAX-99), relative=1, thickness=0)
        txt('Modern apartment',20,346,17,DEEP,True); txt('TZS 1,450,000',20,374,15,BLUE,True); txt('/ month',148,379,8,MUTED)
        txt('⌖ Near your selected area',20,409,8,MUTED)
        for i,(v,l) in enumerate([('2','Beds'),('1','Bath'),('74 m²','Area')]):
            x=20+i*119; rr(x,440,108,55,11,PALE); txt(v,x+54,448,10,DEEP,True,'center'); txt(l,x+54,471,7,MUTED,False,'center')
        txt('About this place',20,516,11,DEEP,True); ptext('Bright apartment with secure entry, transit nearby and flexible viewing times.',20,540,345,8,MUTED,leading=12)
        rr(20,583,350,66,12,white,LINE); photo(31,596,40,40,'people2'); txt('LISTED BY',82,592,6.5,MUTED,True); txt('Alex Morgan  ✓',82,607,8,DEEP,True); txt('Verified member',82,625,7,GREEN,True); txt('›',350,605,15,MUTED,False,'center')
        bottom_sheet_button('Message owner',700)
    elif kind in apartment_gallery:
        topbar('Property photos', True, '')
        c.linkRect('Back to listing', 'assetdetail', (12, YMAX-90, 51, YMAX-45), relative=1, thickness=0)
        txt('Modern apartment', 20, 107, 19, DEEP, True)
        txt('2 beds  ·  74 m²', 20, 141, 10, INK)
        caption, image_key = apartment_gallery[kind]
        rr(12, 186, 366, 333, 18, DEEP)
        frame = ImageReader(PHOTO[image_key])
        c.drawImage(frame, 20, YMAX-460, 350, 260, preserveAspectRatio=True, anchor='c')
        txt(caption, 29, 476, 14, white, True)
        position = list(apartment_gallery).index(kind) + 1
        txt(f'{position} of {len(apartment_gallery)}', 360, 480, 10, white, False, 'right')
        for i, (destination, (label, key)) in enumerate(apartment_gallery.items()):
            x = 20 + i*180
            selected = kind == destination
            rr(x, 542, 170, 123, 16, PALE if selected else white, BLUE if selected else LINE)
            photo(x+5, 547, 160, 83, key)
            txt(label, x+13, 641, 10, DEEP, selected)
            if selected:
                txt('✓', x+153, 641, 11, BLUE, True, 'right')
            else:
                c.linkRect(f'View {label}', destination, (x, YMAX-665, x+170, YMAX-542), relative=1, thickness=0)
        linked_button('Back to listing', 'assetdetail')
    elif kind=='food':
        topbar('Food delivery',False,'♡'); txt('DELIVERY AREA',20,96,7,MUTED,True); txt('Detected area',20,111,12,DEEP,True); txt('Change',365,114,7,BLUE,True,'right')
        searchbar('Dishes or restaurants',130)
        for i,lab in enumerate(['All','Local','Fast food','Drinks','Vegan']):
            x=42+i*76; rr(x-23,188,48,48,24,PALE); food_filter_icon(lab,x,202); txt(lab,x,241,7,MUTED,False,'center')
        txt('Restaurants near you',20,270,12,DEEP,True); txt('See all',365,272,8,BLUE,True,'right')
        thumb_card(20,295,170,'The Food Box','Local food','food','25–35 min delivery')
        thumb_card(200,295,170,'Green Fork Kitchen','Burgers','food2','20–30 min delivery')
        txt('Popular dishes',20,496,12,DEEP,True)
        for i, dish in enumerate(food_box_menu[:2]):
            y = 523 + i*91
            rr(20, y, 350, 79, 16, white, LINE)
            photo(27, y+7, 66, 65, dish.image)
            txt(dish.name, 107, y+13, 12, DEEP, True)
            txt(tzs(dish.price), 107, y+42, 10, INK)
            txt('Add  +', 353, y+30, 10, BLUE, True, 'right')
        bottom('Food')
    elif kind=='menu':
        topbar('Restaurant', True, '♡')
        photo(20, 98, 350, 137, 'food', stock=True)
        txt('The Food Box', 20, 247, 19, DEEP, True)
        txt('25–35 min  ·  Delivery ' + tzs(delivery_fee), 20, 278, 10, INK)
        txt('★ 4.8 (320)', 368, 278, 9, NAVY, True, 'right')
        for i, label in enumerate(('Popular', 'Mains', 'Sides', 'Drinks')):
            pill(label, 20+i*90, 312, 80, i == 0)
        for i, dish in enumerate(food_box_menu):
            y = 358 + i*115
            rr(20, y, 350, 103, 18, white, LINE)
            photo(27, y+7, 88, 89, dish.image)
            txt(dish.name, 127, y+12, 13, DEEP, True)
            txt(dish.description, 127, y+36, 9, MUTED)
            txt(tzs(dish.price), 127, y+69, 11, INK, True)
            if dish.quantity:
                quantity_control(280, y+61, dish.quantity)
            else:
                rr(298, y+61, 60, 30, 15, BLUE)
                txt('Add  +', 328, y+69, 9, white, True, 'center')
        count = sum(dish.quantity for dish in basket)
        bottom_sheet_button(f'View basket  ·  {count} items  ·  {tzs(basket_subtotal)}', 734)
    elif kind=='cart':
        topbar('Checkout')
        header('Your basket', 'The Food Box  ·  Delivery in 25–35 min', 101)
        rr(20, 157, 350, 184, 18, white, LINE)
        for i, dish in enumerate(basket):
            y = 157 + i*92
            if i:
                line(108, y, 355, y)
            photo(29, y+11, 67, 69, dish.image)
            txt(dish.name, 108, y+14, 12, DEEP, True)
            txt(tzs(dish.price*dish.quantity), 356, y+15, 10, INK, True, 'right')
            quantity_control(108, y+44, dish.quantity)
        for y, label, value in [(362, 'Delivery address', '12 Market Street'),
                                (445, 'Payment method', 'Mobile money ending in 4321')]:
            rr(20, y, 350, 71, 16, PALE)
            txt(label, 35, y+12, 9, MUTED, True)
            txt(value, 35, y+33, 11, DEEP, True)
            txt('Change', 355, y+33, 9, BLUE, True, 'right')
        total = basket_subtotal + delivery_fee
        rr(20, 542, 350, 139, 18, white, LINE)
        for i, (label, amount) in enumerate([('Subtotal', basket_subtotal), ('Delivery', delivery_fee)]):
            y = 558 + i*26
            txt(label, 35, y, 10, INK)
            txt(tzs(amount), 355, y, 10, INK, False, 'right')
        line(35, 614, 355, 614)
        txt('Total', 35, 632, 14, DEEP, True)
        txt(tzs(total), 355, 632, 14, DEEP, True, 'right')
        linked_button('Place order  ·  ' + tzs(total), 'tracking')
    elif kind=='services':
        topbar('Services',False,''); searchbar('Search services or providers')
        header('What do you need?',None,155); txt('Serving your detected area',20,180,8,MUTED); txt('Change',365,180,7,BLUE,True,'right')
        for i,lab in enumerate(['Plumber','Electrician','Carpenter','Cleaning','Technician','Painter','Moving','More']):
            x=20+(i%4)*89; y=205+(i//4)*85; rr(x,y,78,72,12,PALE); service_icon(lab,x+39,y+10,22); txt(lab,x+39,y+43,7,INK,True,'center')
        service_icon('Top service providers',26,374,18); txt('Top service providers',40,374,12,DEEP,True)
        providers = [
            ('Brightline Home Tech', 'Wi-Fi, cameras and IT', 'TZS 45,000', 'service'),
            ('Northstar Plumbing', 'Plumbing and water systems', 'TZS 32,000', 'service2'),
            ('ElectroFix', 'Electrical installation', 'TZS 38,000', 'service3'),
        ]
        for i, (name, specialty, price, portrait) in enumerate(providers):
            y = 402 + i*117
            rr(20, y, 350, 104, 18, white, LINE)
            photo(29, y+10, 76, 84, portrait)
            txt(name, 117, y+12, 12, DEEP, True)
            txt(specialty, 117, y+36, 9, INK)
            line(117, y+59, 356, y+59)
            txt('★ 4.9  ·  Nearby', 117, y+72, 8, NAVY, True)
            txt('From ' + price, 356, y+71, 9, BLUE, True, 'right')
            if i == 0:
                c.linkRect('Open provider profile', 'provider', (20, YMAX-y-104, 370, YMAX-y), relative=1, thickness=0)
        bottom('Services')
    elif kind=='provider':
        topbar('Provider profile',True,'♡'); photo(20,99,350,173,'service',stock=True)
        txt('Brightline Home Tech',20,289,17,DEEP,True); txt('Wi-Fi & networking',20,315,8,MUTED); txt('★ 4.9  ·  Verified',20,339,9,DEEP,True)
        txt('157 reviews  ›',365,339,9,BLUE,True,'right')
        c.linkRect('Read provider reviews', 'provider_reviews', (255,YMAX-369,370,YMAX-325), relative=1, thickness=0)
        txt('Service area',20,384,11,DEEP,True); txt('Serves your area and nearby areas',20,407,8,MUTED)
        txt('Services',20,445,11,DEEP,True)
        for i,(name,price) in enumerate([('Wi-Fi setup','From TZS 45,000'),('Camera installation','From TZS 80,000'),('Network troubleshooting','From TZS 35,000')]):
            y=469+i*54; line(20,y,370,y); txt(name,20,y+13,8,INK,True); txt(price,365,y+13,8,BLUE,True,'right')
        linked_button('Request a service', 'service_request', 700)
    elif kind=='service_request':
        topbar('Request a service')
        rr(20,101,350,70,12,PALE); photo(30,111,50,50,'service'); txt('Brightline Home Tech',91,119,9,DEEP,True); txt('Wi-Fi setup  •  From TZS 45,000',91,141,7,MUTED)
        txt('JOB DETAILS',20,190,8,BLUE,True)
        for label,value,y in [('Request title *','Wi-Fi setup',213),('Preferred location','Detected area  •  Change',274),('Preferred date / time','Saturday morning',335),('Budget (optional)','Enter amount in local currency',396)]:
            rr(20,y,350,45,11,PALE); txt(label,34,y+7,6.5,MUTED,True); txt(value,34,y+24,7.5,MUTED if label.startswith('Budget') else INK,label=='Preferred location')
        rr(20,456,350,83,11,PALE); txt('Describe what you need',34,469,8,MUTED); ptext(WIFI_REQUEST,34,493,319,9,INK,leading=13)
        txt('Add photos (optional)  +',20,564,8,BLUE,True)
        rr(20,590,66,62,10,PALE); txt('+',53,607,16,BLUE,True,'center')
        linked_button('Send request', 'service_sent', 700)
    elif kind=='service_sent':
        topbar('Request sent',True,'✓')
        c.setFillColor(HexColor('#E8F7F2')); c.circle(195,YMAX-218,39,fill=1,stroke=0); txt('✓',195,198,28,GREEN,True,'center')
        txt('Your request was sent',195,275,15,DEEP,True,'center')
        ptext('Brightline Home Tech can review the details and reply in Messages. You can agree on a visit time in the conversation.',43,306,304,8,MUTED,leading=12)
        rr(20,390,350,88,12,PALE); txt('REQUEST SUMMARY',34,403,7,BLUE,True); txt('Wi-Fi setup',34,422,9,DEEP,True); txt('Request SR-1048  •  Received',34,441,7,GREEN,True); txt('Selected area  •  Saturday morning',34,458,6.5,MUTED)
        linked_button('Open conversation', 'service_chat', 514)
        rr(20,574,350,46,12,white,LINE); txt('Back to services',195,589,9,BLUE,True,'center')
        c.linkRect('Back to services', 'services', (20, YMAX-620, 370, YMAX-574), relative=1, thickness=0)
        txt('A notification will appear when the provider replies.',195,652,7,MUTED,False,'center')
    elif kind=='service_chat':
        topbar('Brightline Home Tech', True, '')
        c.linkRect('Back to Messages', 'inbox', (12, YMAX-89, 49, YMAX-46), relative=1, thickness=0)
        rr(20, 101, 350, 99, 18, white, LINE)
        photo(31, 115, 59, 65, 'service')
        txt('Wi-Fi setup', 102, 114, 14, DEEP, True)
        txt('Request SR-1048', 102, 139, 10, INK)
        txt('View provider  ›', 102, 166, 9, BLUE, True)
        c.linkRect('View provider', 'provider', (20, YMAX-200, 370, YMAX-101), relative=1, thickness=0)
        txt('Today', 195, 223, 9, MUTED, False, 'center')
        txt('Your request', 356, 258, 9, MUTED, True, 'right')
        rr(82, 280, 288, 117, 18, HexColor('#EAF4FF'))
        ptext(WIFI_REQUEST, 98, 296, 256, 11, INK, leading=16)
        txt('Preferred time · Saturday morning', 98, 370, 9, NAVY, True)
        txt('Brightline Home Tech', 32, 430, 9, MUTED, True)
        rr(20, 451, 283, 87, 18, PALE)
        ptext(WIFI_REPLY, 36, 467, 250, 11, INK, leading=16)
        linked_button('Review proposed visit', 'visit_review', 568)
        rr(20, 749, 282, 48, 24, white, LINE)
        txt('Write a reply…', 38, 765, 10, MUTED)
        rr(312, 749, 58, 48, 24, PALE)
        txt('Send', 341, 765, 10, MUTED, True, 'center')
    elif kind in ('visit_review', 'visit_confirmed', 'visit_accepted'):
        confirmed = kind != 'visit_review'
        topbar('Visit details' if confirmed else 'Review visit', not confirmed, '')
        if not confirmed:
            c.linkRect('Back to conversation', 'service_chat', (12, YMAX-89, 49, YMAX-46), relative=1, thickness=0)

        txt('Visit confirmed' if confirmed else 'Proposed visit', 20, 106, 21, DEEP, True)
        txt('Request SR-1048', 20, 141, 10, MUTED)
        tint = HexColor('#EBF6F2') if confirmed else HexColor('#EDF4FF')
        rr(20, 179, 350, 125, 18, tint)
        rr(33, 201, 67, 77, 14, white)
        txt('DEC', 66, 213, 9, NAVY, True, 'center')
        txt('05', 66, 229, 22, DEEP, True, 'center')
        txt('Saturday, 5 December 2026', 114, 197, 12, DEEP, True)
        txt(ALTERNATE_VISIT_TIME if kind == 'visit_accepted' else '10:00 AM', 114, 226, 18, DEEP, True)
        txt('East Africa Time (UTC+3)', 114, 263, 9, INK)

        rr(20, 325, 350, 169, 18, white, LINE)
        photo(32, 339, 57, 58, 'service')
        txt('Wi-Fi setup', 103, 344, 14, DEEP, True)
        txt('Brightline Home Tech', 103, 370, 10, INK)
        line(35, 412, 355, 412)
        ptext(WIFI_REQUEST, 35, 430, 320, 11, INK, leading=16)
        if kind == 'visit_accepted':
            rr(20, 519, 350, 92, 18, PALE)
            txt('Brightline Home Tech', 35, 533, 11, DEEP, True)
            ptext(f'Yes, {ALTERNATE_VISIT_TIME} works. I’ll see you on Saturday for the router setup.', 35, 556, 308, 11, INK, leading=16)
        if confirmed:
            linked_button('Back to services', 'services')
        else:
            txt('Need a different time?', 20, 532, 12, DEEP, True)
            txt('Suggest another time  ›', 20, 558, 10, BLUE, True)
            c.linkRect('Suggest another time', 'visit_suggest', (20, YMAX-589, 370, YMAX-549), relative=1, thickness=0)
            linked_button('Confirm visit', 'visit_confirmed')
    elif kind in ('visit_suggest', 'visit_pending'):
        pending = kind == 'visit_pending'
        proposed_date = 'Saturday, 5 December 2026'
        proposed_time = ALTERNATE_VISIT_TIME
        note = 'I will be home after lunch. Would this time work?'
        topbar('Visit request' if pending else 'Suggest another time', not pending, '')
        if not pending:
            c.linkRect('Back to visit proposal', 'visit_review', (12, YMAX-89, 49, YMAX-46), relative=1, thickness=0)
        rr(20, 101, 350, 87, 18, white, LINE)
        photo(31, 114, 58, 60, 'service')
        txt('Wi-Fi setup', 102, 112, 14, DEEP, True)
        txt('Brightline Home Tech', 102, 138, 10, INK)
        txt('Request SR-1048', 102, 158, 9, MUTED)
        if pending:
            rr(20, 211, 350, 113, 18, HexColor('#FFF4E4'))
            txt('Awaiting provider reply', 36, 228, 17, DEEP, True)
            ptext('Your suggested time has been sent. The visit is booked once Brightline Home Tech accepts.', 36, 263, 312, 11, INK, leading=16)
            txt('Your suggestion', 20, 356, 13, DEEP, True)
            rr(20, 387, 350, 185, 18, white, LINE)
            txt(proposed_date, 36, 403, 12, DEEP, True)
            txt(proposed_time, 36, 429, 18, DEEP, True)
            txt('East Africa Time (UTC+3)', 36, 460, 10, MUTED)
            line(36, 487, 354, 487)
            ptext(note, 36, 506, 312, 11, INK, leading=16)
            txt('View notifications  ›', 195, 639, 10, BLUE, True, 'center')
            c.linkRect('View notifications', 'notifications', (20, YMAX-668, 370, YMAX-627), relative=1, thickness=0)
            linked_button('Back to services', 'services')
        else:
            txt('Provider suggested', 20, 215, 10, MUTED)
            txt('Sat, 5 Dec  ·  10:00 AM', 20, 237, 13, DEEP, True)
            txt('Your preferred time', 20, 299, 15, DEEP, True)
            rr(20, 334, 350, 148, 18, white, LINE)
            for i, (label, value) in enumerate([('Date', proposed_date), ('Time', proposed_time)]):
                y = 348 + i*67
                txt(label, 36, y, 9, MUTED)
                txt(value, 36, y+19, 12, INK, True)
                txt('Change', 354, y+20, 9, BLUE, True, 'right')
            line(36, 405, 354, 405)
            txt('East Africa Time (UTC+3)', 22, 496, 10, MUTED)
            txt('Note to provider (optional)', 20, 551, 12, DEEP, True)
            rr(20, 580, 350, 78, 16, PALE)
            ptext(note, 36, 597, 315, 11, INK, leading=16)
            linked_button('Send suggestion', 'visit_pending')
    elif kind in ('service_completed', 'service_review', 'service_review_done'):
        writing = kind == 'service_review'
        finished = kind == 'service_review_done'
        title = 'Review submitted' if finished else ('Review the visit' if writing else 'Service completed')
        topbar(title, not finished, '')
        if not finished:
            destination = 'service_completed' if writing else 'notifications'
            c.linkRect('Back', destination, (12, YMAX-89, 49, YMAX-46), relative=1, thickness=0)
        rr(20, 107, 350, 99, 18, white, LINE)
        photo(31, 120, 65, 71, 'service')
        txt('Wi-Fi setup', 109, 121, 15, DEEP, True)
        txt('Brightline Home Tech', 109, 150, 11, INK)
        txt('Request SR-1048', 109, 176, 9, MUTED)
        if kind == 'service_completed':
            rr(20, 232, 350, 130, 18, HexColor('#EBF6F2'))
            txt('Visit completed', 36, 249, 18, DEEP, True)
            txt('Saturday, 5 December 2026', 36, 282, 11, INK)
            ptext('Brightline Home Tech marked your Wi-Fi setup as complete.', 36, 310, 308, 10, INK, leading=15)
            txt('Work summary', 20, 393, 13, DEEP, True)
            ptext('Installed the router and checked the signal in the back room.', 20, 420, 335, 12, INK, leading=18)
            txt('Maybe later', 195, 680, 11, BLUE, True, 'center')
            c.linkRect('Maybe later', 'services', (20, YMAX-711, 370, YMAX-663), relative=1, thickness=0)
            linked_button('Write a review', 'service_review')
        else:
            txt('How was your visit?' if writing else 'Your review', 20, 239, 18, DEEP, True)
            rr(20, 284, 350, 88, 18, PALE)
            for i in range(5):
                txt('★' if i < WIFI_REVIEW_STARS else '☆', 55 + 42*i, 301, 24, NAVY, True, 'center')
            txt(f'{WIFI_REVIEW_STARS} of 5', 350, 310, 12, DEEP, True, 'right')
            txt('Comment (optional)' if writing else 'Your comment', 20, 403, 12, DEEP, True)
            rr(20, 434, 350, 110, 16, white, LINE)
            ptext(WIFI_REVIEW_TEXT, 36, 453, 316, 12, INK, leading=18)
            visibility = 'Your review will appear on the provider’s profile.' if writing else 'Your review has been added to the provider’s profile.'
            ptext(visibility, 24, 569, 338, 10, MUTED, leading=15)
            if writing:
                linked_button('Submit review', 'service_review_done')
            else:
                linked_button('View public review', 'provider_reviews', 660)
                txt('Back to services', 195, 746, 10, BLUE, True, 'center')
                c.linkRect('Back to services', 'services', (20, YMAX-775, 370, YMAX-729), relative=1, thickness=0)
    elif kind == 'provider_reviews' or kind in review_filters:
        selected = review_filters.get(kind)
        topbar('Provider reviews', True, '')
        c.linkRect('Provider profile', 'provider', (12, YMAX-89, 49, YMAX-46), relative=1, thickness=0)
        photo(21, 104, 53, 55, 'service')
        txt('Brightline Home Tech', 88, 108, 15, DEEP, True)
        txt('Wi-Fi & networking', 88, 136, 10, INK)

        rr(20, 184, 350, 165, 18, PALE)
        txt('4.9', 39, 218, 35, DEEP, True)
        txt('out of 5', 42, 266, 10, INK)
        txt('157 reviews', 41, 297, 10, MUTED)
        txt('Filter by rating', 153, 190, 8, NAVY, True)
        totals = [144, 9, 3, 1, 0]
        for i, count in enumerate(totals):
            stars = 5-i
            y = 210 + i*26
            if selected == stars:
                rr(145, y-5, 215, 22, 10, HexColor('#DEEBFC'))
            txt(f'{5-i} ★', 153, y, 9, NAVY, True)
            rr(186, y+4, 130, 7, 3, LINE)
            if count:
                width = 130*count/sum(totals)
                rr(186, y+4, width, 7, min(3, width/2), BLUE)
            txt(str(count), 352, y, 9, INK, False, 'right')

            c.linkRect(f'Show {stars}-star reviews', f'provider_reviews_{stars}',
                       (145, YMAX-y-18, 360, YMAX-y+6), relative=1, thickness=0)

        heading = f'Recent {selected}-star reviews' if selected else 'Recent reviews'
        txt(heading, 20, 379, 14, DEEP, True)
        if selected:
            txt('Show all', 355, 382, 10, BLUE, True, 'right')
            c.linkRect('Show all reviews', 'provider_reviews', (295, YMAX-407, 368, YMAX-368), relative=1, thickness=0)
        reviews = [
            ('Amara Jones', 'Wi-Fi setup', '5 Dec 2026', WIFI_REVIEW_STARS, WIFI_REVIEW_TEXT),
            ('Alex M.', 'Camera installation', '3 Dec 2026', 5,
             'The installer walked me through the camera settings before leaving.'),
            ('Maya T.', 'Wi-Fi setup', '2 Dec 2026', 3,
             'The router works well, but I needed a second visit to get the guest network running.'),
            ('Sam K.', 'Network troubleshooting', '28 Nov 2026', 2,
             'The signal still drops in one room. I have asked the team to take another look.'),
        ]
        visible_reviews = [review for review in reviews if selected is None or review[3] == selected]
        if not visible_reviews:
            rr(20, 412, 350, 126, 18, white, LINE)
            txt(f'No {selected}-star reviews yet', 36, 433, 13, DEEP, True)
            ptext('Choose another rating above to read customer feedback.', 36, 469, 312, 11, MUTED)
        for i, (name, service, date, stars, body) in enumerate(visible_reviews[:2]):
            y = 412 + i*153
            rr(20, y, 350, 139, 18, white, LINE)
            txt(name, 36, y+14, 12, DEEP, True)
            txt(date, 353, y+16, 9, MUTED, False, 'right')
            txt('★'*stars + '☆'*(5-stars), 36, y+38, 12, NAVY)
            txt(service, 128, y+41, 9, MUTED)
            ptext(body, 36, y+67, 311, 11, INK, leading=16)
        linked_button('View provider profile', 'provider')
    elif kind=='connect':
        topbar('Connect',False,'⌕'); pill('Friends',20,98,160,True); pill('Dating',190,98,160)
        txt('People in your area',20,147,13,DEEP,True); txt('Preferences',365,150,8,BLUE,True,'right')
        for i,(name,age,kind) in enumerate([('Jordan','26 • Business analyst','people2'),('Amara','22 • Student','people3'),('Sam','28 • Designer','people4'),('Taylor','30 • Office professional','people')]):
            x=20+(i%2)*180; y=177+(i//2)*258; thumb_card(x,y,170,name,age,kind,'View profile  ›')
        bottom('Connect')
    elif kind=='member':
        topbar('Profile',True,'⋯')
        # Profile cover and overlapping portrait follow the richer Yuster reference.
        rr(20,98,350,122,14,DEEP)
        c.setStrokeColor(HexColor('#31558C')); c.setLineWidth(1.4)
        for pts in [[(35,193),(105,145),(170,190),(242,130),(347,179)],[(42,122),(108,184),(188,126),(260,185),(349,126)]]:
            for (x1,y1),(x2,y2) in zip(pts,pts[1:]): line(x1,y1,x2,y2,HexColor('#31558C'),1.1)
        for x,y in [(35,193),(105,145),(170,190),(242,130),(347,179),(42,122),(108,184),(188,126),(260,185),(349,126)]:
            c.setFillColor(BLUE); c.circle(x,YMAX-y,3,fill=1,stroke=0)
        photo(31,166,82,82,'people2',stock=True); rr(89,221,24,24,12,white); txt('✓',101,226,10,GREEN,True,'center')
        txt('Jordan, 26',126,174,16,white,True); txt('Business analyst',126,198,8,HexColor('#C9D8F1')); txt('⌖  Nearby',126,212,7,HexColor('#C9D8F1'))
        rr(20,260,350,62,12,white,LINE)
        for i,(value,label) in enumerate([('12','Posts'),('156','Connections'),('8','Reviews')]):
            x=78+i*117
            if i: line(x-58,271,x-58,311,LINE,1)
            txt(value,x,270,13,DEEP,True,'center'); txt(label,x,292,7,MUTED,False,'center')
        txt('About',20,344,10,DEEP,True); ptext('Curious about design, community projects and finding great local coffee.',20,364,342,7.5,MUTED,leading=11)
        txt('Interests',20,412,10,DEEP,True)
        pill('Design',20,433,73,True); pill('Travel',101,433,70); pill('Food',179,433,66); pill('Volunteering',253,433,105)
        txt('My skills',20,481,9,DEEP,True)
        pill('Communication',20,501,113,True); pill('Research',141,501,84); pill('Project planning',233,501,125)
        txt('Shared connections',20,556,9,DEEP,True); txt('4 people you both know',20,576,7.5,MUTED); txt('Report or block',365,576,7.5,BLUE,True,'right')
        bottom_sheet_button('Send a message',700)
    elif kind=='safety':
        topbar('Safety options',True,'?')
        rr(20,101,350,65,12,PALE); photo(30,109,48,48,'people2'); txt('Jordan, 26',91,117,9,DEEP,True); txt('Profile report',91,137,7,MUTED)
        ptext('Why are you reporting this profile?',20,188,350,16,DEEP,True,leading=19)
        txt('Choose the closest match.',20,216,8,MUTED)
        reasons=['Fake or misleading profile','Harassment or unwanted contact','Scam or suspicious activity','Inappropriate content']
        for i,label in enumerate(reasons):
            y=250+i*61; rr(20,y,350,49,11,white,LINE); c.setStrokeColor(LINE); c.setLineWidth(1.2); c.circle(40,YMAX-y-24,7,fill=0,stroke=1); txt(label,60,y+16,8,INK)
        rr(20,505,350,57,11,HexColor('#EAF4FF')); c.setStrokeColor(BLUE); c.setLineWidth(1); c.roundRect(33,YMAX-530,14,14,3,fill=0,stroke=1); txt('Block this profile too',60,518,8,DEEP,True); txt('OPTIONAL',355,520,6,BLUE,True,'right'); txt('They will not be able to contact you.',60,537,7,MUTED)
        ptext('Your report is private. Blocking is optional and can be changed later.',24,584,322,7.5,MUTED,leading=10)
        txt('Select a reason to submit your report.',195,644,7.5,MUTED,False,'center')
        rr(20,700,350,46,12,HexColor('#B8C3D1')); txt('Send report',195,715,9,white,True,'center')
        txt('Cancel',195,763,8,BLUE,True,'center')
    elif kind=='safety_done':
        topbar('Report received',True,'✓')
        c.setFillColor(HexColor('#E8F7F2')); c.circle(195,YMAX-234,39,fill=1,stroke=0); txt('✓',195,214,28,GREEN,True,'center')
        txt('Thanks for letting us know',195,292,14,DEEP,True,'center')
        ptext('Your report was sent privately for review. The reported person is not notified who sent it.',43,322,304,8,MUTED,leading=12)
        rr(20,391,350,69,12,PALE); txt('WHAT HAPPENS NEXT',34,405,7,BLUE,True); ptext('Our team will review the report and take action if it breaks our community rules.',34,423,315,7.5,INK,leading=10)
        rr(20,493,350,46,12,BLUE); txt('Back to Connect',195,508,9,white,True,'center')
        rr(20,553,350,46,12,white,LINE); txt('Privacy & safety settings',195,568,9,BLUE,True,'center')
        txt('Manage blocked profiles and contact controls in settings.',195,629,7,MUTED,False,'center')
    elif kind=='inbox':
        topbar('Messages', False, '')
        searchbar('Search conversations', 99)
        pill('All', 20, 157, 64, True)
        txt('Archive', 364, 164, 9, BLUE, True, 'right')
        threads = [
            ('Order support', ORDER_REPLY, 'The Food Box · Order #JX7842', 'food', 'Now', 1),
            ('Jordan', 'Sure — happy to share. What would you like to know?', 'Connect', 'people2', '12 min', 1),
            ('Brightline Home Tech', WIFI_REPLY, 'Wi-Fi setup · SR-1048', 'service', '1 hr', 1),
            ('Maya Thompson', 'Would you like to arrange a viewing?', 'Modern apartment', 'people3', 'Yesterday', 0),
            ('Kisiwa Kitchen', 'Your order is on the way.', 'Food order', 'food', 'Yesterday', 0),
        ]
        unread_threads = sum(thread[-1] > 0 for thread in threads)
        pill(f'Unread ({unread_threads})', 92, 157, 92)
        row_height = 107
        rr(20, 207, 350, len(threads)*row_height, 18, white, LINE)
        for i, (name, preview, context, avatar, when, unread) in enumerate(threads):
            y = 207 + i*row_height
            if i:
                line(95, y, 355, y)
            photo(31, y+18, 52, 52, avatar, circular=True)
            txt(name, 95, y+13, 11, DEEP, bool(unread))
            txt(when, 355, y+15, 8, MUTED, False, 'right')
            ptext(preview, 95, y+34, 225, 9.5, INK, leading=13)
            txt(context, 95, y+77, 8, MUTED)
            chat_destination = {'Order support': 'order_support_chat', 'Brightline Home Tech': 'service_chat', 'Jordan': 'chat'}.get(name)
            if chat_destination:
                c.linkRect('Open conversation', chat_destination,
                           (20, YMAX-y-row_height, 370, YMAX-y), relative=1, thickness=0)
            if unread:
                rr(334, y+43, 22, 22, 11, BLUE)
                txt(str(unread), 345, y+47, 9, white, True, 'center')
        bottom('Home')
    elif kind=='chat':
        topbar('Jordan',True,'☎'); txt('Online now',55,82,7,GREEN,True)
        rr(20,111,350,53,12,PALE); photo(30,119,36,36,'people2'); txt('PROFILE CONVERSATION',78,119,6.5,BLUE,True); txt('Jordan  •  Business analyst',78,135,8,DEEP,True); txt('View profile  ›',355,135,7,BLUE,True,'right')
        txt('TODAY',195,186,6.5,MUTED,True,'center')
        rr(20,202,252,53,14,PALE); ptext('Hi! Thanks for checking out my profile.',33,219,225,8,INK)
        rr(120,271,250,66,14,HexColor('#EAF4FF')); ptext('Hi Jordan! I’d like to hear more about your community projects.',133,284,221,8,INK,leading=12)
        rr(20,353,268,55,14,PALE); ptext('Sure — happy to share. What would you like to know?',33,369,240,8,INK,leading=12)
        txt('Keep personal details private until you feel comfortable.',195,444,7,MUTED,False,'center')
        rr(20,757,298,45,23,PALE); txt('Write a message...',36,772,8,MUTED); rr(326,757,44,45,23,BLUE); txt('➤',348,771,12,white,True,'center')
    elif kind=='create':
        topbar('Create a post')
        header('What are you posting?','Fields adapt to the type you choose.',101)
        pill('Asset',20,159,100,True); pill('Food',130,159,100); pill('Service',240,159,110)
        txt('POST DETAILS',20,213,8,BLUE,True)
        for label,value,y in [('Title *','e.g. Studio apartment for rent',237),('Asset type *','Choose a category',298),('Price • local currency','Enter amount in market currency',359),('Location','Selected area  •  Change',420)]:
            rr(20,y,350,45,11,PALE); txt(label,34,y+7,7,MUTED,True); txt(value,34,y+24,8,INK if label=='Location' else HexColor('#98A4B3'),label=='Location')
        rr(20,480,350,77,11,PALE); txt('Description',34,493,8,MUTED); txt('Add clear details for people...',34,518,8,HexColor('#98A4B3'))
        rr(20,576,350,72,11,PALE); txt('Add photos  +',195,604,9,BLUE,True,'center')
        txt('Visibility: Selected area',20,671,7,MUTED); txt('Change  ›',365,671,7,BLUE,True,'right')
        bottom_sheet_button('Review post',735)
    elif kind=='preview':
        topbar('Review post',True,'⋯')
        header('Check before publishing','Confirm the details and where people can find this post.',101)
        photo(20,155,350,166,'home',stock=True)
        rr(32,169,78,20,10,white); txt('FOR RENT',71,175,6.5,BLUE,True,'center')
        txt('Modern apartment',20,338,14,DEEP,True); txt('Asset  •  Rental',20,360,7.5,MUTED)
        rr(20,382,350,58,11,PALE); txt('PRICE',34,393,6.5,BLUE,True); txt('As entered  •  current market currency',34,410,8,DEEP,True)
        rr(20,451,350,74,11,PALE); txt('DESCRIPTION',34,462,6.5,BLUE,True); ptext('Bright, well-maintained apartment with natural light and flexible viewing times.',34,479,320,7.5,INK,leading=10)
        txt('⌖  Selected area',20,548,8,DEEP,True); txt('Visible to people browsing this area',20,568,7,MUTED)
        rr(20,605,350,46,12,white,LINE); txt('Edit details',195,620,9,BLUE,True,'center')
        bottom_sheet_button('Publish post',687)
    elif kind=='publish_done':
        topbar('Post published',False,'✓')
        c.setFillColor(HexColor('#E8F7F2')); c.circle(195,YMAX-210,39,fill=1,stroke=0); txt('✓',195,190,28,GREEN,True,'center')
        txt('Your post is live',195,276,15,DEEP,True,'center')
        ptext('People browsing your selected area can now discover it. You can edit or remove it from My posts.',43,308,304,8,MUTED,leading=12)
        rr(20,382,350,78,12,PALE); photo(30,392,68,58,'home',stock=True); txt('Modern apartment',110,393,9,DEEP,True); txt('Asset  •  Rental',110,413,7,MUTED); c.setFillColor(GREEN); c.circle(114,YMAX-441,3,fill=1,stroke=0); txt('Live in selected area',122,437,7,GREEN,True)
        bottom_sheet_button('View your post',483)
        rr(20,544,350,46,12,white,LINE); txt('Share post',195,559,9,BLUE,True,'center')
        txt('Create another post',20,621,7,BLUE,True); txt('My posts  ›',365,621,7,BLUE,True,'right')
    elif kind=='tracking':
        topbar('Order tracking',True,'⋯'); txt('The Food Box',20,100,14,DEEP,True); txt('Order #JX7842  •  In progress',20,124,8,MUTED)
        # Lightweight map illustration with roads, a delivery route and labeled endpoints.
        rr(20,151,350,211,12,HexColor('#EAF2F8'))
        c.saveState()
        # Neighborhood blocks
        for bx,by,bw,bh in [(32,166,61,47),(117,166,75,37),(220,165,54,52),(294,165,60,38),
                            (39,244,49,42),(132,230,59,55),(230,242,60,45),(310,230,43,56),
                            (32,311,75,37),(127,307,48,42),(212,310,69,38),(302,304,53,46)]:
            rr(bx,by,bw,bh,6,white)
        # Roads and route
        line(20,224,370,224,HexColor('#D2DFE9'),8); line(104,151,104,362,HexColor('#D2DFE9'),8)
        line(286,151,286,362,HexColor('#D2DFE9'),8); line(20,294,370,294,HexColor('#D2DFE9'),8)
        line(104, 294, 104, 224, BLUE, 3)
        line(104, 224, 286, 224, BLUE, 3)
        c.setFillColor(white); c.setStrokeColor(BLUE); c.setLineWidth(2); c.circle(104,YMAX-294,8,fill=1,stroke=1)
        c.setFillColor(BLUE); c.circle(104,YMAX-294,3,fill=1,stroke=0)
        c.setFillColor(GREEN); c.circle(286,YMAX-224,7,fill=1,stroke=0)
        rr(58,308,92,23,11,white); txt('The Food Box',104,315,8,INK,True,'center')
        rr(232,187,108,23,11,white); txt('12 Market Street',286,194,8,INK,True,'center')
        c.restoreState()
        rr(20, 382, 350, 83, 18, HexColor('#EBF6F2'))
        txt('Out for delivery', 35, 398, 15, DEEP, True)
        txt('Your rider has picked up your order.', 35, 427, 9, INK)
        txt('Est. arrival', 353, 397, 9, INK, False, 'right')
        txt('In 12 min', 353, 417, 14, DEEP, True, 'right')

        rr(20, 481, 350, 99, 18, white, LINE)
        txt('Order progress', 35, 495, 11, DEEP, True)
        milestones = ['Confirmed', 'Preparing', 'Picked up', 'Delivered']
        line(56, 537, 332, 537, LINE, 3)
        line(56, 537, 240, 537, BLUE, 3)
        for i, label in enumerate(milestones):
            x = 56 + 92*i
            rr(x-6, 531, 12, 12, 6, BLUE if i < 3 else LINE)
            if i < 2:
                txt('✓', x, 532, 8, white, True, 'center')
            txt(label, x, 551, 8, DEEP if i < 3 else MUTED, i == 2, 'center')
        rr(20, 604, 350, 63, 16, PALE)
        txt('Need help with this order?', 35, 616, 10, INK, True)
        txt('Ask about a delay or delivery issue.', 35, 640, 8, MUTED)
        txt('Contact support  ›', 354, 617, 8, BLUE, True, 'right')
        c.linkRect('Contact support', 'order_help', (20, YMAX-667, 370, YMAX-604), relative=1, thickness=0)
        linked_button('View order details', 'order_details')
    elif kind=='order_details':
        topbar('Order details', True, '')
        c.linkRect('Back to tracking', 'tracking', (12, YMAX-89, 49, YMAX-46), relative=1, thickness=0)
        header('The Food Box', 'Order #JX7842', 101)
        txt('Items ordered', 20, 172, 12, DEEP, True)
        rr(20, 200, 350, 192, 18, white, LINE)
        for i, dish in enumerate(basket):
            y = 200 + i*96
            if i:
                line(106, y, 355, y)
            photo(29, y+12, 68, 70, dish.image)
            txt(dish.name, 109, y+22, 12, DEEP, True)
            txt(f'Qty {dish.quantity}', 109, y+49, 9, MUTED)
            txt(tzs(dish.quantity*dish.price), 355, y+22, 10, INK, True, 'right')
        rr(20, 410, 350, 124, 18, PALE)
        for i, (label, amount) in enumerate([('Subtotal', basket_subtotal), ('Delivery', delivery_fee)]):
            y = 425 + i*25
            txt(label, 35, y, 10, INK)
            txt(tzs(amount), 355, y, 10, INK, False, 'right')
        line(35, 476, 355, 476)
        txt('Order total', 35, 490, 13, DEEP, True)
        txt(tzs(basket_subtotal + delivery_fee), 355, 490, 13, DEEP, True, 'right')
        rr(20, 553, 350, 119, 18, white, LINE)
        for i, (label, value) in enumerate([('Deliver to', '12 Market Street'),
                                            ('Payment method', 'Mobile money ending in 4321')]):
            y = 565 + i*55
            txt(label, 35, y, 9, MUTED)
            txt(value, 35, y+17, 11, DEEP, True)
        linked_button('Track order', 'tracking')
    elif kind in ('order_help', 'order_help_sent'):
        composing = kind == 'order_help'
        topbar('Order support', composing, '')
        if composing:
            c.linkRect('Back to tracking', 'tracking', (12, YMAX-89, 49, YMAX-46), relative=1, thickness=0)
        rr(20, 101, 350, 86, 18, white, LINE)
        photo(29, 110, 66, 68, 'food')
        txt('The Food Box', 108, 114, 13, DEEP, True)
        txt('Order #JX7842', 108, 138, 10, INK)
        txt('Out for delivery', 108, 159, 9, MUTED)
        if composing:
            txt('What do you need help with?', 20, 218, 16, DEEP, True)
            reasons = ('Delivery timing', 'Delivery instructions', 'Something else')
            for i, reason in enumerate(reasons):
                y = 263 + 58*i
                selected = i == 0
                rr(20, y, 350, 49, 15, HexColor('#EFF6FF') if selected else white,
                   BLUE if selected else LINE)
                c.setStrokeColor(BLUE if selected else MUTED)
                c.circle(44, YMAX-y-25, 7, fill=0, stroke=1)
                if selected:
                    c.setFillColor(BLUE)
                    c.circle(44, YMAX-y-25, 4, fill=1, stroke=0)
                txt(reason, 63, y+16, 11, INK, selected)
            txt('Your message', 20, 461, 12, DEEP, True)
            rr(20, 490, 350, 107, 16, white, LINE)
            ptext(ORDER_QUESTION, 35, 507, 314, 11, INK, leading=17)
            linked_button('Send request', 'order_help_sent')
        else:
            rr(20, 216, 350, 104, 18, HexColor('#EBF6F2'))
            txt('Request received', 38, 233, 18, DEEP, True)
            ptext('Support will reply in Messages about this order.', 38, 271, 307, 10, INK)
            txt('Your request', 20, 354, 13, DEEP, True)
            rr(20, 386, 350, 140, 18, white, LINE)
            txt('Delivery timing', 37, 403, 12, DEEP, True)
            ptext(ORDER_QUESTION, 37, 436, 311, 11, INK, leading=17)
            linked_button('Open support chat', 'order_support_chat', 665)
            rr(20, 728, 350, 46, 12, white, LINE)
            txt('Back to tracking', 195, 742, 10, BLUE, True, 'center')
            c.linkRect('Back to tracking', 'tracking', (20, YMAX-774, 370, YMAX-728), relative=1, thickness=0)
    elif kind=='order_support_chat':
        topbar('Order support', True, '')
        c.linkRect('Back to Messages', 'inbox', (12, YMAX-89, 49, YMAX-46), relative=1, thickness=0)
        rr(20, 102, 350, 77, 18, white, LINE)
        photo(30, 112, 55, 55, 'food')
        txt('The Food Box', 98, 117, 13, DEEP, True)
        txt('Order #JX7842', 98, 144, 10, MUTED)
        txt('Track order  ›', 356, 132, 9, BLUE, True, 'right')
        c.linkRect('Track order', 'tracking', (20, YMAX-179, 370, YMAX-102), relative=1, thickness=0)
        txt('Today', 195, 205, 9, MUTED, False, 'center')
        txt('You', 357, 245, 9, MUTED, True, 'right')
        rr(90, 266, 280, 92, 18, HexColor('#EAF4FF'))
        ptext(ORDER_QUESTION, 106, 281, 248, 11, INK, leading=16)
        txt('Order support', 32, 385, 9, MUTED, True)
        rr(20, 406, 278, 83, 18, PALE)
        ptext(ORDER_REPLY, 36, 422, 246, 11, INK, leading=16)
        rr(20, 749, 282, 48, 24, white, LINE)
        txt('Write a reply…', 38, 765, 10, MUTED)
        rr(312, 749, 58, 48, 24, PALE)
        txt('Send', 341, 765, 10, MUTED, True, 'center')
    elif kind=='empty':
        topbar('Search results',True,'☷'); searchbar('Apartments, services, food...',101)
        pill('Filters applied',20,158,120,True); txt('Edit filters',365,167,8,BLUE,True,'right')
        c.setStrokeColor(HexColor('#C5DDF7')); c.setLineWidth(3); c.circle(195,YMAX-330,42,fill=0,stroke=1)
        line(225,360,245,380,HexColor('#C5DDF7'),4)
        txt('No matches yet',195,405,14,DEEP,True,'center')
        ptext('Try changing the search or adjusting your location to see more options.',48,438,294,8,MUTED,leading=12)
        rr(32,501,326,44,11,BLUE); txt('Clear filters',195,516,9,white,True,'center')
        rr(32,559,326,44,11,white,LINE); txt('Change search area',195,574,9,BLUE,True,'center')
        txt('Your search and saved preferences stay available.',195,632,7,MUTED,False,'center')
        bottom('Assets')
    elif kind=='profile':
        topbar('Profile',False,'⚙')
        rr(20,98,350,108,14,DEEP)
        # Quiet connected-line cover gives the account page the same profile identity.
        c.setStrokeColor(HexColor('#31558C')); c.setLineWidth(1.2)
        for pts in [[(34,183),(100,133),(161,183),(226,126),(355,178)],[(38,117),(111,184),(181,124),(258,179),(357,122)]]:
            for (x1,y1),(x2,y2) in zip(pts,pts[1:]): line(x1,y1,x2,y2,HexColor('#31558C'),1)
        for x,y in [(34,183),(100,133),(161,183),(226,126),(355,178),(38,117),(111,184),(181,124),(258,179),(357,122)]:
            c.setFillColor(BLUE); c.circle(x,YMAX-y,2.5,fill=1,stroke=0)
        photo(31,151,78,78,'people')
        txt('Amara Jones',123,159,15,white,True); txt('Community member',123,183,8,HexColor('#C9D8F1')); txt('⌖  Current area',123,197,7,HexColor('#C9D8F1'))
        rr(20,242,350,58,12,white,LINE)
        for i,(value,label) in enumerate([('3','Posts'),('156','Connections'),('8','Reviews')]):
            x=78+i*117
            if i: line(x-58,252,x-58,290,LINE,1)
            txt(value,x,252,12,DEEP,True,'center'); txt(label,x,273,6.5,MUTED,False,'center')
        txt('About',20,317,9,DEEP,True); ptext('Connecting with people, services and opportunities in my community.',20,336,342,7,MUTED,leading=10)
        txt('My interests',20,376,9,DEEP,True)
        pill('Community',20,395,91,True); pill('Services',119,395,76); pill('Food',203,395,62)
        rr(20,439,168,38,11,BLUE); txt('Edit profile',104,451,8,white,True,'center')
        rr(198,439,172,38,11,white,LINE); txt('Preview profile',284,451,8,BLUE,True,'center')
        txt('ACCOUNT',20,497,7,BLUE,True)
        for i,(label,detail,icon) in enumerate([('My activity','Posts, saved items, messages & orders','▦'),('Location & currency','Current market • local currency','⌖'),('Privacy & safety','Account controls','◈'),('Help & support','Get assistance','?')]):
            y=512+i*56; line(20,y+48,370,y+48); txt(icon,31,y+9,11,BLUE,True); txt(label,60,y+5,8.5,DEEP,True); txt(detail,60,y+24,6.5,MUTED); txt('›',356,y+8,13,MUTED,False,'center')
        bottom('Profile')
    elif kind=='notifications':
        topbar('Notifications',False,'⚙')
        pill('All', 20, 100, 64, True)
        pill('Unread (3)', 92, 100, 92)
        txt('Mark all read', 364, 108, 9, BLUE, True, 'right')
        groups = [
            ('Today', [
                ('Wi-Fi setup completed', 'Brightline Home Tech · SR-1048', 'View service', 'service', 'Now', True),
                ('Visit confirmed', f'Brightline Home Tech · Sat, 5 Dec · {ALTERNATE_VISIT_TIME}', 'View appointment', 'service', 'Earlier', False),
                ('Out for delivery', 'The Food Box · Order #JX7842', 'Track order', 'food', '12 min', True),
                ('Jordan sent a message', 'Connect conversation', 'Open chat', 'people2', '1 hr', True),
                ('Your provider replied', 'Brightline Home Tech · Wi-Fi setup', 'Open conversation', 'service', '1 hr', False),
            ]),
            ('Yesterday', [
                ('New homes near you', 'Matches for your saved search', 'View homes', 'home', '18:40', False),
            ]),
        ]
        y = 150
        for day, notices in groups:
            txt(day, 20, y, 12, DEEP, True)
            y += 29
            for title, detail, action, avatar, when, unread in notices:
                fill = HexColor('#F1F7FF') if unread else white
                rr(20, y, 350, 80, 16, fill, LINE)
                photo(32, y+16, 44, 44, avatar, circular=True)
                txt(title, 88, y+13, 11, DEEP, unread)
                txt(when, 355, y+15, 8, MUTED, False, 'right')
                txt(detail, 88, y+35, 9, INK)
                txt(action + '  ›', 88, y+53, 9, BLUE, True)
                destination = {'View service': 'service_completed', 'View appointment': 'visit_accepted', 'Open conversation': 'service_chat',
                               'Track order': 'tracking', 'Open chat': 'chat', 'View homes': 'assets'}[action]
                c.linkRect(action, destination, (20, YMAX-y-80, 370, YMAX-y), relative=1, thickness=0)
                if unread:
                    txt('Unread', 355, y+54, 8, NAVY, True, 'right')
                y += 87
            y += 9
        bottom('Home')
    else:
        topbar('JAYTRIX Connect')
    # home indicator
    rr(157,831,76,4,3,HexColor('#253043'))
    YMAX=H

def cover():
    c.setFillColor(DEEP); c.rect(0,0,W,H,fill=1,stroke=0)
    c.setFillColor(NAVY); c.circle(W+25,H-15,200,fill=1,stroke=0); c.setFillColor(BLUE); c.circle(W-5,H+15,115,fill=1,stroke=0)
    txt('JAYTRIX SYSTEMS  /  PRODUCT DESIGN',50,66,9,CYAN,True)
    ptext('Connect<br/>UI flow & screen design',50,91,600,30,white,True,leading=39)
    ptext('A connected experience for assets, food, services and people.',50,190,560,13,HexColor('#D8E7F7'),leading=19)
    rr(638,72,156,118,14,white)
    logo=ImageReader(LOGO); lw,lh=logo.getSize(); scale=min(138/lw,98/lh); dw,dh=lw*scale,lh*scale
    c.drawImage(logo,647+(138-dw)/2,H-(82+dh),dw,dh,mask='auto')
    # Core route and the four parallel discovery areas.
    rr(50,250,135,42,10,HexColor('#123E79'),HexColor('#3467A8')); txt('Welcome',117,264,8,white,True,'center')
    txt('→',204,263,12,CYAN,True,'center')
    rr(225,250,135,42,10,HexColor('#123E79'),HexColor('#3467A8')); txt('Home',292,264,8,white,True,'center')
    txt('FOUR DISCOVERY AREAS',50,319,8,CYAN,True)
    for i,l in enumerate(['Assets','Food','Services','Connect']):
        x=50+i*99
        rr(x,341,88,42,10,HexColor('#123E79'),HexColor('#3467A8')); txt(l,x+44,355,8,white,True,'center')
    txt('Shared flows: Messages  •  Orders  •  Profile & settings',50,414,9,HexColor('#D8E7F7'))
    ptext(f'{len(screens)} screen concepts • 4 core discovery areas • English interface • detected location • market-aware currency and availability',50,H-117,720,10,HexColor('#C3D7EF'),leading=15)
    txt('DESIGN DRAFT  •  OCTOBER 2026',50,H-41,8,HexColor('#A8C4E4'),True)
    c.showPage()

cover()
for idx,(num,name,flow,why,nxt,kind) in enumerate(screens,1):
    c.bookmarkPage(kind)
    # paper backdrop and flow heading
    c.setFillColor(PALE); c.rect(0,0,W,H,fill=1,stroke=0)
    c.setFillColor(white); c.roundRect(25,20,285,H-40,20,fill=1,stroke=0)
    c.saveState(); c.translate(48,23); c.scale(.61,.61); draw_screen(kind); c.restoreState()
    # right-hand annotation region
    x=360
    txt(f'SCREEN {idx:02d}  /  {len(screens)}',x,41,8,BLUE,True)
    ptext(name,x,60,430,24,DEEP,True,leading=29)
    txt('USER FLOW',x,124,8,BLUE,True)
    ptext(flow,x,143,430,11,INK,leading=16)
    line(x,195,W-36,195,LINE,1)
    txt('DESIGN INTENT',x,216,8,BLUE,True)
    ptext(why,x,235,420,10,INK,leading=15)
    txt('KEY ELEMENTS',x,300,8,BLUE,True)
    elem={
      **dict.fromkeys(apartment_gallery, 'Full photo • selected thumbnail • return to listing'),
      'visit_suggest': 'Original proposal • preferred date and time • optional note',
      'service_completed': 'Request reference • completion date • work summary',
      'service_review': 'Star rating • optional comment • review visibility',
      'provider_reviews': 'Rating filters • recent reviews • service names',
      **dict.fromkeys(review_filters, 'Selected rating • matching feedback • show all'),
      'service_review_done': 'Submitted rating • comment • provider profile visibility',
      'visit_accepted': 'Provider reply • agreed time • request reference',
      'visit_pending': 'Pending status • suggested visit • note to provider',
      'visit_review': 'Local date and time • service request • confirm or discuss',
      'visit_confirmed': 'Agreed appointment • provider • request reference',
      'service_chat': 'Job summary • preferred time • provider reply • message composer',
      'order_help': 'Order reference • issue selection • message',
      'order_help_sent': 'Request status • submitted message • support chat',
      'order_support_chat': 'Original question • support reply • order tracking • reply field',
      'splash':'Brand mark • Dar harbor background • fast app entry','welcome':'Clear value • get started • existing account','auth':'Email or phone • password guidance • legal terms','login':'Email or phone • password • recovery link • sign-in action','reset':'Email reset link • phone code • secure recovery','reset_code':'Masked phone • 6-digit code • email link option','reset_new':'New password • confirmation • password guidance','reset_done':'Success state • account security • sign-in action','home':'Universal search • detected area • manual change • four core areas','assets':'Category filters • local price • location • save','assetdetail':'Gallery • price • features • message owner','food':'Restaurant discovery • dietary categories • availability','menu':'Restaurant details • menu • item choices • basket','cart':'Address • payment • fees • order total','services':'Service categories • selected area • provider coverage • starting price','provider':'Trust signals • service area • request action','service_request':'Job description • preferred time • location • local budget','service_sent':'Request receipt • provider conversation • status updates','connect':'Friends / Dating • age eligibility • preferences • profile cards','member':'About • interests • message • report or block','safety':'Select concern • optional block • private review','safety_done':'Private receipt • review steps • block management','inbox':'Recent threads • unread status • profile / service / item context','chat':'Contextual conversation • profile or item link • message composer','create':'Post type • localized price • area • photos • review','preview':'Content review • selected audience • market-aware price','publish_done':'Success state • visibility • view and manage actions','order_details':'Dishes and quantities • fee breakdown • delivery and payment','tracking':'Order state • delivery estimate • milestones • support contact','profile':'Posts • saves • orders • detected location • currency • privacy','notifications':'Order, message and service activity • unread state • direct destination','empty':'Clear filters • adjust location • retry search'}[kind]
    ptext(elem,x,319,420,10,INK,leading=15)
    rr(x,397,420,70,12,HexColor('#EAF4FF'))
    txt('NEXT IN FLOW',x+14,410,7,BLUE,True)
    ptext(nxt,x+14,429,388,10,DEEP,True,leading=13)
    # footer
    line(30,H-28,W-30,H-28,LINE,.8); txt('JAYTRIX CONNECT  •  UI FLOW DESIGN',30,H-14,7,MUTED,True); txt(f'{idx+1:02d}',W-31,H-14,7,MUTED,True,'right')
    c.showPage()

# Market adaptation principles appendix.
c.setFillColor(PALE); c.rect(0,0,W,H,fill=1,stroke=0)
txt('DESIGN PRINCIPLES',48,42,8,BLUE,True)
txt('Adapt the experience to each market',48,62,23,DEEP,True)
ptext('Keep one familiar English interface while adjusting location, currency, available services and payment options to the detected market.',48,99,730,9,INK,leading=13)
principles=[
 ('01  English & accessibility','Use clear English copy, readable type and screen-reader labels; keep layouts comfortable to scan.'),
 ('02  Prices & payments','Use TZS in Tanzania. As other markets are added, use their configured local currency and show only supported payment methods.'),
 ('03  Dates, time & units','Format dates, time, distance and measurements for the detected market. Keep units clear in listings, delivery estimates and service requests.'),
 ('04  Places & availability','Detect the nearby area when location access is allowed; keep a manual location control. Show listings and services only where they can be fulfilled.'),
 ('05  Trust & account','Provide locally suitable phone formats, verification steps, privacy controls, safety guidance and support routes.'),
 ('06  Consistent navigation','Keep the four main discovery areas and shared messages/profile paths recognizable as market-specific details change.')
]
for i,(title,body) in enumerate(principles):
    col=i%2; row=i//2; x=48+col*390; y=153+row*112
    rr(x,y,352,92,12,white,LINE)
    txt(title,x+15,y+13,9,DEEP,True)
    ptext(body,x+15,y+34,320,8,INK,leading=11)
rr(48,507,742,42,10,HexColor('#EAF4FF'))
ptext('<b>Design rule:</b> explain why location access helps, detect nearby places when allowed, and let people adjust their location in settings.',62,520,710,8,DEEP,leading=11)
line(30,H-28,W-30,H-28,LINE,.8); txt('JAYTRIX CONNECT  •  MARKET ADAPTATION',30,H-14,7,MUTED,True); txt(f'{len(screens)+2:02d}',W-31,H-14,7,MUTED,True,'right')
c.showPage()

# Image credits and editable asset references.
c.setFillColor(PALE); c.rect(0,0,W,H,fill=1,stroke=0)
txt('ASSET REFERENCES',48,42,8,BLUE,True)
txt('Demo image sources',48,62,23,DEEP,True)
ptext('The UI screens use varied sample photography to show how listings, meals, vehicles, providers and member profiles can look. These images are visual placeholders for the design concept.',48,99,730,9,INK,leading=13)
sources=[
 ('Home exterior','photo-1600585154340-be6161a56a0c'),('Home interior','photo-1600607687939-ce8a6c25118c'),
 ('Vehicle','photo-1666667932522-cf318fd48a76'),('Pasta dish','photo-1676471771228-c4cdbfbd2a7f'),
 ('Burger','photo-1568901346375-23c9450c58cd'),('Salad bowl','photo-1512621776951-a57141f2eefd'),
 ('Woman profile','photo-1573497019707-1c04de26e58c'),('Man profile','photo-1500648767791-00dcc994a43e'),
 ('Woman profile 2','photo-1534528741775-53994a69daeb'),('Man profile 2','photo-1506794778202-cad84cf45f1d'),
 ('Electrician at work','photo-1621905251918-48416bd8575a')]
for i,(label,pid) in enumerate(sources):
    col=i//6; row=i%6; x=48+col*390; y=151+row*55
    rr(x,y,352,45,10,white,LINE)
    txt(label,x+13,y+8,8,DEEP,True)
    url='https://images.unsplash.com/'+pid
    ptext(f'<link href="{url}" color="#1478F2">Open image source ↗</link>',x+13,y+24,320,7,BLUE)
ptext('The UI uses demo photos listed in design_assets/IMAGE_SOURCES.md. Opening background: Dar Es Salaam Waterfront by David Stanley, cropped and color-graded for the phone screen; <link href="https://commons.wikimedia.org/wiki/File:Dar_Es_Salaam_Waterfront_(34472394020).jpg" color="#1478F2">photo source</link> • <link href="https://creativecommons.org/licenses/by/2.0/" color="#1478F2">CC BY 2.0</link>. The reference composition follows supplied view.jpg. The supplied JAYTRIX SYSTEMS logo appears on the cover and splash. Review the <link href="https://unsplash.com/license" color="#1478F2">Unsplash license</link> before reusing stock photos.',48,504,740,8,MUTED,leading=12)
line(30,H-28,W-30,H-28,LINE,.8); txt('JAYTRIX CONNECT  •  IMAGE SOURCES',30,H-14,7,MUTED,True); txt(f'{len(screens)+3:02d}',W-31,H-14,7,MUTED,True,'right')
c.showPage()

c.save(); print(OUT)
