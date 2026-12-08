#ifndef OPENLIGHT_SCAN_GEOMETRY_H
#define OPENLIGHT_SCAN_GEOMETRY_H
#include <math.h>
// Both rays and the camera centre are expressed in projector coordinates.
// The projector ray (x,y,1) is parameterized by axial depth in millimetres.
static inline double ol_depth(double x, double y, double u, double v, double w,
                              double tx, double ty, double tz, double tolerance) {
    double a=x*x+y*y+1, b=x*u+y*v+w, c=u*u+v*v+w*w;
    double p=x*tx+y*ty+tz, q=u*tx+v*ty+w*tz, den=a*c-b*b;
    if (!(den > 1e-9*a*c)) return 0;
    double z=(c*p-b*q)/den, t=(b*p-a*q)/den;
    double dx=z*x-t*u-tx, dy=z*y-t*v-ty, dz=z-t*w-tz;
    if (!(z>0 && t>0 && dx*dx+dy*dy+dz*dz <= tolerance*tolerance)) return 0;
    return z;
}
#endif
