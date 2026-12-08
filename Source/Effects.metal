#include <metal_stdlib>
using namespace metal;

float noise2(float2 p) {
    return fract(sin(dot(floor(p), float2(127.1,311.7))) * 43758.54);
}
float luminance(float3 rgb) { return dot(rgb,float3(0.2126,0.7152,0.0722)); }

// All inputs are in projector UV space. One branch is selected for a whole draw.
float3 expandedEffect(int id,float2 uv,float2 p,float radius,float angle,float t,float k,
                      float3 scan,float edge) {
    const float tau = 6.2831853;
    float2 grid = p * (10.0*k);
    float2 cell = fract(grid)-0.5;
    float seed = noise2(grid);
    float l = luminance(scan);
    float3 ice = float3(0.06,0.70,1.0), hot = float3(1.0,0.19,0.025);
    switch (id) {
        case 16: { // Caustic interference
            float h = sin(grid.x+sin(grid.y+t))+sin(grid.y-t+cos(grid.x*0.8));
            return mix(ice,float3(1),0.55)*pow(saturate(1.0-abs(h)),5.0);
        }
        case 17: { // Faceted cells: two nearest moving sites
            float first=8.0,second=8.0;
            for (int y=-1;y<=1;y++) for (int x=-1;x<=1;x++) {
                float2 offset=float2(x,y);
                float n=noise2(floor(grid)+offset);
                float2 site=offset+0.32*sin(float2(n*42,n*71)+t);
                float dist=length(site-cell);
                second=min(second,max(first,dist));first=min(first,dist);
            }
            return mix(hot,ice,first)*exp(-14.0*(second-first));
        }
        case 18: { // Pinwheel aperture
            float arm=fract(angle/tau*8.0+radius*k*2.0-t*0.25);
            return mix(hot,ice,radius)*smoothstep(0.1,0.5,arm);
        }
        case 19: { // Orbiting beads
            float2 q=float2(fract(angle/tau*12.0-t)*2.0-1.0,(radius-0.34)*12*k);
            return ice*exp(-5.0*dot(q,q));
        }
        case 20: { // Staggered climbing windows
            float h=fract(uv.y*4*k+t*0.4+noise2(float2(floor(grid.x),0)));
            return mix(ice,float3(1),h)*step(abs(cell.x),0.32)*smoothstep(0.6,0.98,h);
        }
        case 21: { // Two ripple sources
            float sum=cos(length(p-float2(.3,0))*40*k-t*4)+cos(length(p+float2(.3,0))*40*k-t*4);
            return mix(ice,hot,saturate(0.5+0.25*sum))*abs(sum)*0.5;
        }
        case 22: { // Radar with trailing sweep
            float trail=fract(t*0.16-angle/tau);
            return float3(.12,1,.34)*exp(-8.0*trail)*(0.45+0.55*pow(abs(cos(radius*30*k)),16.0));
        }
        case 23: { // Star tunnel
            float z=1.0/max(radius,.018);
            float2 tile=float2(angle/tau*32.0,z*k-t);
            return mix(ice,float3(1),noise2(tile))*pow(saturate(1.0-2.0*length(fract(tile)-0.5)),4.0);
        }
        case 24: { // Chromatic woven bands
            float warp=cos(grid.x*3+t),weft=cos(grid.y*3-t);
            return (warp>weft ? ice : hot)*smoothstep(-.35,.8,max(warp,weft));
        }
        case 25: { // Aurora curtains
            float h=uv.y-0.5-0.15*sin(grid.x*.5+t)-0.07*cos(grid.x*1.8-t);
            return mix(ice,float3(.54,.1,1),uv.y)*exp(-abs(h)*11)*(0.65+0.35*cos(grid.x*7+t));
        }
        case 26: { // Cell-local expanding pulses
            float ring=fract(t*.45+seed)*.72;
            return mix(ice,hot,seed)*exp(-36*abs(length(cell)-ring));
        }
        case 27: { // Diagonal hatching
            float d=sin((p.x+p.y)*46*k-t*4);
            return mix(float3(.05,.01,.10),float3(1,.84,.24),smoothstep(.4,.65,d)*(.55+.45*cos(grid.y-t)));
        }
        case 28: return mix(ice,hot,fract(t*.18+uv.y))*saturate(edge*3.0);
        case 29: { // Light travels through similar scene intensities
            float target=0.5+0.48*sin(t);
            return mix(scan,float3(1),.6)*exp(-abs(l-target)*22*k);
        }
        case 30: { // Scan halftone
            float dotSize=(0.08+0.39*l)*(.85+.15*cos(t*3));
            return mix(ice,scan,0.65)*(1.0-smoothstep(dotSize,dotSize+.04,length(cell)));
        }
        case 31: { // Scan relief: shadow and grazing highlight
            return mix(scan*.25,hot,saturate(edge*(2+sin(t))*k))*(.7+.3*cos(t+l*tau));
        }
        case 32: { // Traversing disparity slice
            float plane=.5+.48*sin(t*.75);
            return ice*exp(-abs(scan.r-plane)*42*k)*step(.0001,scan.r);
        }
        case 33: { // Disparity terraces
            float band=fract(scan.r*12*k-t*.3);
            return mix(hot,ice,scan.r)*smoothstep(.6,.95,band)*step(.0001,scan.r);
        }
        case 34: return hot*pow(.5+.5*cos(scan.r*36*k-t*4),10.0);
        default: { // Distance-field reveal
            float threshold=.5+.5*sin(t);
            return mix(ice,float3(1,.8,.4),scan.r)*smoothstep(threshold-.03,threshold+.03,scan.r*k);
        }
    }
}

float2 studioRotate(float2 v,float angle) {
    float c=cos(angle),s=sin(angle);
    return float2(c*v.x-s*v.y,s*v.x+c*v.y);
}
float3 studioField(int index,float2 p,float t,float k,float pulse) {
    int scene=index/4, space=index%4;
    float radius=length(p),angle=atan2(p.y,p.x);
    float2 q=p*k;
    if(space==1) q=studioRotate(q,2.8*sin(radius*5-t*.4)+t*.18);
    if(space==2) q=float2(angle/6.2831853,log(max(.025,radius))*.36+t*.12)*k;
    if(space==3) q=studioRotate(abs(fract(q*2.0+.5)-.5),.7*sin(t*.4));
    float2 g=q*8.0, tile=floor(g), cell=fract(g)-.5;
    float n=noise2(tile), h=0, band=0;
    switch(scene) {
    case 0: { // Bent sheets with specular fringes
        float sheet=q.y+.14*sin(g.x+t)+.06*sin(2.3*g.x-t);
        h=exp(-17*abs(sin(sheet*12)));band=sheet+t*.06;break; }
    case 1: { // Electric branches
        float x=q.x+.1*sin(9*q.y+t)+.035*sin(29*q.y-2*t);
        h=exp(-45*min(abs(x),abs(abs(x)-.22*abs(sin(q.y*6+t)))));band=q.y;break; }
    case 2: { // Tilted glass slats
        float z=fract(q.y*13+sin(t+q.x*7)*.5);h=.1+.9*pow(z,4.0);band=z*.5+q.x;break; }
    case 3: { // Cilia swaying independently
        float bend=cell.x-.3*sin(t*2+n*6+cell.y*2);
        h=exp(-17*abs(bend))*(1.-smoothstep(.27,.5,abs(cell.y)));band=n+cell.y*.25;break; }
    case 4: { // Firefly trails
        float theta=t*(.55+n)+n*9;float2 v=cell-.28*float2(cos(theta),sin(theta*1.3));
        h=exp(-12*length(v))+0.4*exp(-20*abs(length(cell)-.28));band=n+t*.08;break; }
    case 5: { // Animated contour topography
        float z=sin(g.x+t*.5)+sin(g.y-.7*t)+cos(length(g)*1.4);
        h=pow(.5+.5*cos(z*9),14.0);band=z*.18;break; }
    case 6: { // Lissajous wire
        float d=10.;for(int j=0;j<36;j++){float u=float(j)*.174533+t*.07;
            d=min(d,length(q-.35*float2(sin(3*u+t*.23),sin(2*u))));}
        h=exp(-32*d);band=q.x-q.y;break; }
    case 7: { // Folding diamonds
        float v=abs(cell.x)+abs(cell.y)-.35-.23*sin(t+n*6);
        h=exp(-23*abs(v));band=n+v;break; }
    case 8: { // Slime membrane
        float v=sin(g.x+sin(g.y+t))+cos(g.y-sin(g.x-t));
        h=smoothstep(.05,.55,v)*(.35+.65*exp(-4*abs(v-.55)));band=v*.27;break; }
    case 9: { // Arc switches
        float az=atan2(cell.y,cell.x)+t*(1.+n);
        h=exp(-32*abs(length(cell)-.31))*smoothstep(-.35,.12,cos(2*az));band=n+az*.15;break; }
    case 10: { // Wave interference lattice
        float v=sin(g.x*2+t)*cos(g.y*2-t)+sin((g.x+g.y)*1.3+t*.3);
        h=exp(-7*abs(v));band=q.y+.2*cos(t);break; }
    case 11: { // Curled smoke filaments
        float2 v=q;for(int j=0;j<4;j++)v+=.14*sin(v.yx*(4.+float(j))+t*.3+float(j));
        h=pow(.5+.5*cos(29*v.x),7.0);band=v.y;break; }
    case 12: { // Eclipse with an offset occulting disk
        float d=length(q),occ=length(q-.16*float2(cos(t),sin(t)));
        h=exp(-18*abs(d-.36))+.6*(1.-smoothstep(.34,.36,d))*smoothstep(.28,.31,occ);band=d-.1*t;break; }
    case 13: { // Cubic isometric stairways
        float2 b=float2(q.x*8+q.y*4,q.y*8);
        float2 c=fract(b);float z=noise2(b);
        h=(c.x+c.y>1.?.9:.4)*(.55+.45*cos(z*6+t));band=z+c.y*.12;break; }
    case 14: { // Orbiting magnetic poles
        float2 a=.27*float2(cos(t*.5),sin(t*.5));
        float f=atan2(q.y-a.y,q.x-a.x)-atan2(q.y+a.y,q.x+a.x);
        h=pow(.5+.5*cos(12*f-t),10.0);band=f*.15;break; }
    case 15: { // Mirrored wing veins
        float u=abs(q.x),v=q.y+.35*sin(u*8-t*.6);
        h=exp(-15*abs(sin(v*19+u*5)))*exp(-u*.8);band=u+v;break; }
    case 16: { // Tilted falling prisms
        float2 b=float2(g.x,g.y+t*(.6+noise2(float2(tile.x,0))));
        float2 c=abs(fract(b)-.5);h=pow(saturate(1.-1.7*max(c.x,c.y)),2.);
        band=noise2(b)+c.y*.25;break; }
    case 17: { // Braid strands, staggered over-under
        float a=g.x*.72+t;
        float d1=abs(q.y-.21*sin(a)),d2=abs(q.y+.21*sin(a));
        h=exp(-23*min(d1,d2));band=(d1<d2?.13:.61)+.12*cos(a);break; }
    case 18: { // Tidal spirals from neighbouring cells
        float a=atan2(cell.y,cell.x);
        h=exp(-5*abs(sin(a+length(cell)*14-t-n*5)));band=length(cell)+n;break; }
    default: { // Lanterns rising from a wavering horizon
        float sky=fract(q.y*3-t*.17+n*.25);
        h=exp(-10*length(float2(cell.x,sky-.5)))+.4*exp(-22*abs(q.y-.12*sin(g.x+t)));
        band=sky*.28+n;break; }
    }
    float3 palette=.55+.45*cos(6.2831853*(band+.11*float(scene)+.03*t)+float3(.1,2.0+space*.18,4.1));
    return saturate(palette*h*(1.15+.4*pulse));
}

kernel void surfaceEffect(texture2d<float,access::write> target [[texture(0)]],
                          texture2d<float,access::sample> scan [[texture(1)]],
                          constant float4 &params [[buffer(0)]],
                          uint2 pixel [[thread_position_in_grid]]) {
    if (pixel.x >= target.get_width() || pixel.y >= target.get_height()) return;
    float2 uv = (float2(pixel)+0.5)/float2(target.get_width(),target.get_height());
    float2 p = (uv-0.5)*float2(1.78,1);
    float pulse = saturate(params.w);
    float t = params.x + 1.25 * pulse, k = params.z * (1.0 + 0.35 * pulse);
    float r = length(p), a = atan2(p.y,p.x);
    float phase = uv.x*6*k-t, gain = 1;
    constexpr sampler smp(coord::normalized,address::clamp_to_edge,filter::linear);
    float3 base = scan.sample(smp,uv).rgb;
    float l = luminance(base);
    float2 d = 1.0/float2(scan.get_width(),scan.get_height());
    float edge = saturate(4.0*length(float2(
        luminance(scan.sample(smp,uv+float2(d.x,0)).rgb)-l,
        luminance(scan.sample(smp,uv+float2(0,d.y)).rgb)-l)));
    if (params.y >= 36 && params.y < 116) {
        target.write(float4(studioField(int(params.y)-36,p,t,k,pulse),1),pixel); return;
    }
    if (params.y >= 16) {
        float3 color=expandedEffect(int(params.y),uv,p,r,a,t,k,base,edge);
        target.write(float4(saturate(color),1),pixel);
        return;
    }
    switch (int(params.y)) {
        case 1: phase = r*8*k-t; break;
        case 2: phase = uv.y*3*k+sin(uv.x*9*k+t)-t; break;
        case 3: phase = a*2+r*5*k-t; break;
        case 4: phase = floor(uv.x*12*k)+floor(uv.y*8*k); gain = 0.5+0.5*cos(3.14159*phase+t); break;
        case 5: phase = sin(p.x*9*k+t)+sin(p.y*6*k-t)+cos(r*7*k+t); break;
        case 6: phase = abs(sin(a*4))*r*12*k-t; break;
        case 7: phase = noise2(uv*40*k); gain = pow(max(0.0,cos(phase*22+t)),12.0); break;
        case 8: phase = p.x*k+sin(p.y*8*k+t)*0.4; gain = pow(abs(cos(phase*11-t)),8.0); break;
        case 9: phase = noise2(float2(floor(uv.x*32*k),0)); gain = pow(fract(uv.y*2+t*0.2+phase),6.0); break;
        case 10: phase = l*4*k-t; gain = edge; break;
        case 11: phase = l*6*k-t; gain = smoothstep(0.25,0.75,cos(phase*6.283)); break;
        case 12: phase = l*3*k+t; gain = l; break;
        case 13: {
            float3 n = base * 2.0 - 1.0;
            float3 light = normalize(float3(cos(t),sin(t),-0.7));
            gain = saturate(dot(n,light)) * scan.sample(smp,uv).a;
            phase = t*0.1 + k*0.15;
            break;
        }
        case 14: phase = base.r*12*k-t; gain = smoothstep(0.0,0.01,base.r); break;
        case 15: phase = base.r*7*k-t; gain = 0.4+0.6*cos(phase*6.283)*cos(phase*6.283); break;
        default: break;
    }
    float3 rgb = 0.5+0.5*cos(6.2831853*phase+float3(0,2.1,4.2));
    if (int(params.y)==12) rgb = mix(rgb,base,0.55);
    target.write(float4(rgb*gain,1),pixel);
}
