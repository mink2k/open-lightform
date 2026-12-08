#include "../Source/ScanGeometry.h"
#include <assert.h>
int main(void) {
    for(int z=250;z<=8000;z+=250) {
        for(int i=-8;i<=8;i++) {
            double x=i/16., y=i/32., cam_x=x-100./z;
            assert(fabs(ol_depth(x,y,cam_x,y,1,100,0,0,1)-z)<1e-5);
        }
    }
    assert(ol_depth(0,0,0,0,1,100,0,0,5)==0);
    assert(ol_depth(0,0,0.1,0,1,100,0,0,5)==0);
    assert(ol_depth(0,0,-0.1,0,1,100,20,0,5)==0);
}
