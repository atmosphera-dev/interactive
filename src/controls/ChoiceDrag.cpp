// SPDX-License-Identifier: LGPL-3.0-or-later
#include "ChoiceDrag.h"

namespace InterActive {

bool ChoiceDrag::held(QQuickItem *control) const
{
    return control && (control->keepMouseGrab() || control->keepTouchGrab());
}

bool ChoiceDrag::release(QQuickItem *control) const
{
    if (!held(control))
        return false;
    control->setKeepMouseGrab(false);
    control->setKeepTouchGrab(false);
    return true;
}

} // namespace InterActive
