#version 450
layout(local_size_x=8,local_size_y=8) in;
layout(rgba8,binding=1) uniform writeonly image2D resultImage;
layout(std140,binding=0) uniform Inputs {vec4 olSystem; vec4 DATE;
// INPUT_FIELDS};
vec4 olPixel,olColor;
#define EPSILON 0.00001
#define saturate(x) clamp(x,0.,1.)
float map(float v,float a,float b,float c,float d){return mix(c,d,(v-a)/(b-a));}
float adobeLum(vec3 c){return dot(c,vec3(.299,.587,.114));}
vec3 hsvToRgb(vec3 c){return c.z*mix(vec3(1),clamp(abs(fract(c.x+vec3(0,2./3.,1./3.))*6.-3.)-1.,0.,1.),c.y);}
vec3 rgbToHsv(vec3 c){float m=max(c.r,max(c.g,c.b)),l=min(c.r,min(c.g,c.b)),d=m-l;
float h=d<1e-7?0.:m==c.r?(c.g-c.b)/d:m==c.g?2.+(c.b-c.r)/d:4.+(c.r-c.g)/d;
return vec3(fract(h/6.),d/max(m,1e-7),m);}
vec4 applyHslOffset(vec4 c,vec3 o){vec3 v=rgbToHsv(c.rgb);float l=v.z*(1.-v.y*.5);
float sat=(l<=0.||l>=1.)?0.:(v.z-l)/min(l,1.-l);l=clamp(l+o.z,0.,1.);
float val=l+clamp(sat+o.y,0.,1.)*min(l,1.-l);return vec4(hsvToRgb(vec3(v.x+o.x,2.*(1.-l/max(val,1e-7)),val)),c.a);}
float olHash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float perlin_noise2(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(olHash(i),olHash(i+vec2(1,0)),f.x),mix(olHash(i+vec2(0,1)),olHash(i+1.),f.x),f.y);}
#define PI 3.14159265359
#define TWO_PI 6.28318530718
#define TIME olSystem.x
#define SLIDE_LENGTH olSystem.y
#define RENDERSIZE vec2(imageSize(resultImage))
#define LF_AUDIO vec4(olSystem.z)
#define gl_FragCoord olPixel
#define gl_FragColor olColor
#define IMG_NORM_PIXEL(tex,coord) textureLod(tex,coord,0.0)
bool LF_isInEdge(float d,float width){return d<=width;}
